import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/usecases/chat_usecases.dart';

part 'chat_event.dart';
part 'chat_state.dart';
part 'chat_bloc.freezed.dart';

// ─── ChatBloc ─────────────────────────────────────────────────────────────────
// In-flight responses are keyed by conversationId and held OUTSIDE the freezed
// state (StreamSubscription / StringBuffer aren't serialisable). This is what
// lets a response keep streaming and persist itself even after the user starts
// a new chat or opens another conversation — it simply stops driving the UI.

@injectable
class ChatBloc extends HydratedBloc<ChatEvent, ChatState> {
  final SendMessageUseCase _sendMessage;
  final SavePartialMessageUseCase _savePartialMessage;
  final GetMessagesUseCase _getMessages;
  final GetCachedMessagesUseCase _getCachedMessages;
  final CreateConversationUseCase _createConversation;

  // In-flight responses, keyed by conversationId. _buffers[cid] accumulates the
  // tokens; _subs[cid] is the live subscription. Both live outside state.
  final Map<String, StreamSubscription<String>> _subs = {};
  final Map<String, StringBuffer> _buffers = {};

  // Generation counter per conversationId. Bumped each time a new stream is
  // installed for a cid; lets us discard onDone/onError from a superseded
  // (orphaned) stream so it can't write into or clobber the reply now
  // streaming on the same conversation.
  final Map<String, int> _streamGen = {};

  // Coalesces UI repaints to ~one per [_repaintThrottle] window instead of one
  // per token, so a long reply doesn't re-parse its whole markdown on every
  // token. Keyed by conversationId. The buffer always holds the full text and
  // _onStreamDone renders the final version, so no tokens are ever dropped.
  final Map<String, Timer> _repaintTimers = {};
  static const Duration _repaintThrottle = Duration(milliseconds: 50);

  ChatBloc({
    required SendMessageUseCase sendMessage,
    required SavePartialMessageUseCase savePartialMessage,
    required GetMessagesUseCase getMessages,
    required GetCachedMessagesUseCase getCachedMessages,
    required CreateConversationUseCase createConversation,
  }) : _sendMessage = sendMessage,
       _savePartialMessage = savePartialMessage,
       _getMessages = getMessages,
       _getCachedMessages = getCachedMessages,
       _createConversation = createConversation,
       super(const ChatState()) {
    on<ChatInitEvent>(_onInit);
    on<ChatSendMessageEvent>(_onSendMessage);
    on<ChatStopGenerationEvent>(_onStopGeneration);
    on<ChatLoadMoreMessagesEvent>(_onLoadMoreMessages);
    on<_ChatStreamTokenEvent>(_onStreamToken);
    on<_ChatStreamDoneEvent>(_onStreamDone);
    on<_ChatStreamErrorEvent>(_onStreamError);
  }

  // ─── Init ──────────────────────────────────────────────────────────────────

  Future<void> _onInit(ChatInitEvent event, Emitter<ChatState> emit) async {
    // Switching conversations NEVER stops an in-flight response. Each one keeps
    // streaming on its own conversationId and persists itself on completion
    // (see _onStreamDone) — it just stops driving the UI. So here we only swap
    // which conversation is on screen.
    final id = event.conversationId;

    // Returning to a conversation whose response is still streaming in the
    // background? Restore its live buffer so the user sees it keep going.
    final live = id == null ? '' : (_buffers[id]?.toString() ?? '');

    emit(
      state.copyWith(
        status: live.isNotEmpty ? ChatStatus.streaming : ChatStatus.loading,
        conversationId: id,
        messages: [],
        streamingBuffer: live,
        currentPage: 0,
        hasMoreMessages: true,
      ),
    );

    if (id == null) {
      // A brand-new chat has nothing to paginate; closing hasMoreMessages here
      // prevents a stray ChatLoadMoreMessagesEvent from reaching the null-guarded
      // _onLoadMoreMessages with conversationId == null.
      emit(state.copyWith(status: ChatStatus.idle, hasMoreMessages: false));
      return;
    }

    // Instant paint from Hive (newest cached messages), then revalidate.
    final cached = await _getCachedMessages(
      GetCachedMessagesParams(
        conversationId: id,
        limit: AppConstants.messagePageSize,
      ),
    );
    cached.fold((_) {}, (msgs) {
      if (msgs.isNotEmpty) {
        emit(
          state.copyWith(
            status: live.isNotEmpty ? ChatStatus.streaming : ChatStatus.idle,
            messages: msgs,
            currentPage: 0,
            hasMoreMessages: msgs.length >= AppConstants.messagePageSize,
          ),
        );
      }
    });

    await _loadMessages(id, page: 0, emit: emit);

    // _loadMessages settles status to idle; if this conversation is still
    // streaming, re-assert the streaming state so the live buffer keeps showing.
    final stillLive = _buffers[id]?.toString() ?? '';
    if (stillLive.isNotEmpty && id == state.conversationId) {
      emit(
        state.copyWith(
          status: ChatStatus.streaming,
          streamingBuffer: stillLive,
        ),
      );
    }
  }

  // ─── Send Message ──────────────────────────────────────────────────────────

  Future<void> _onSendMessage(
    ChatSendMessageEvent event,
    Emitter<ChatState> emit,
  ) async {
    if (state.status == ChatStatus.streaming) return; // guard

    // Ensure a conversation exists. On a brand-new chat there is no
    // conversationId yet — create one first so the message insert doesn't
    // violate the messages.conversation_id foreign key.
    var conversationId = state.conversationId;
    if (conversationId == null || conversationId.isEmpty) {
      final created = await _createConversation(
        CreateConversationParams(
          userId: event.userId,
          title: _titleFromMessage(event.message),
        ),
      );
      final conversation = created.fold((_) => null, (c) => c);
      if (conversation == null) {
        emit(
          state.copyWith(
            status: ChatStatus.error,
            errorMessage: created.fold(
              (f) => f.message,
              (_) => 'Failed to create conversation',
            ),
          ),
        );
        return;
      }
      conversationId = conversation.id;
      emit(state.copyWith(conversationId: conversationId));
    }

    // Optimistic: add user message to UI immediately
    final userMsg = MessageEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      conversationId: conversationId,
      role: MessageRole.user,
      content: event.message,
      createdAt: DateTime.now(),
    );

    emit(
      state.copyWith(
        status: ChatStatus.loading,
        messages: [userMsg, ...state.messages], // newest first
        streamingBuffer: '',
      ),
    );

    // Build message history for AI context (oldest → newest)
    final history = _buildHistory();

    final result = await _sendMessage(
      SendMessageParams(
        conversationId: conversationId,
        userId: event.userId,
        content: event.message,
        messageHistory: history,
      ),
    );

    final cid = conversationId;
    result.fold(
      (failure) => emit(
        state.copyWith(status: ChatStatus.error, errorMessage: failure.message),
      ),
      (stream) {
        // Tear down any stream still in flight for this conversation before
        // installing the new one. Without this a paused/background response can
        // keep its subscription alive and — because the token handler writes by
        // live key lookup — pour its leftover tokens into THIS message's buffer.
        _subs.remove(cid)?.cancel();
        _repaintTimers.remove(cid)?.cancel();

        final buffer = StringBuffer();
        _buffers[cid] = buffer;
        final myGen = (_streamGen[cid] ?? 0) + 1;
        _streamGen[cid] = myGen;
        emit(state.copyWith(status: ChatStatus.streaming, streamingBuffer: ''));

        // Tokens are written straight into the buffer (synchronous + ordered,
        // so onDone always sees the COMPLETE response). The event only nudges
        // the UI to repaint, and only for the conversation on screen. Writes go
        // to the CAPTURED buffer and bail if this stream has been superseded, so
        // a stale stream can never touch the current reply.
        _subs[cid] = stream.listen(
          (token) {
            if (_streamGen[cid] != myGen) return;
            buffer.write(token);
            _scheduleRepaint(cid);
          },
          onDone: () =>
              add(_ChatStreamDoneEvent(conversationId: cid, gen: myGen)),
          onError: (e) => add(
            _ChatStreamErrorEvent(
              conversationId: cid,
              gen: myGen,
              // Map every stream error to a calm, actionable message — never a
              // raw `e.toString()`. StreamException has no toString override, so
              // that would surface the useless "Instance of StreamException".
              // Order matters: StreamTimeoutException is a StreamException, so it
              // must be matched first.
              error: switch (e) {
                StreamTimeoutException() =>
                  'Response timed out. Please try again.',
                StreamException() =>
                  'Connection lost. Check your internet and try again.',
                _ => 'Something went wrong. Please try again.',
              },
            ),
          ),
          cancelOnError: true,
        );
      },
    );
  }

  // ─── Repaint throttle ──────────────────────────────────────────────────────

  /// Schedule at most one repaint per [_repaintThrottle] window. Tokens that
  /// arrive within the window are coalesced; the trailing timer fires once
  /// after the last token, so the latest text always lands on screen.
  void _scheduleRepaint(String cid) {
    if (_repaintTimers[cid]?.isActive ?? false) return;
    _repaintTimers[cid] = Timer(_repaintThrottle, () {
      add(_ChatStreamTokenEvent(conversationId: cid));
    });
  }

  // ─── Stream token received ─────────────────────────────────────────────────

  Future<void> _onStreamToken(
    _ChatStreamTokenEvent event,
    Emitter<ChatState> emit,
  ) async {
    // The token is already in _buffers[cid]; only repaint if this is the
    // conversation currently on screen.
    if (event.conversationId != state.conversationId) return;
    final buf = _buffers[event.conversationId];
    if (buf == null) return;
    emit(
      state.copyWith(
        status: ChatStatus.streaming,
        streamingBuffer: buf.toString(),
      ),
    );
  }

  // ─── Stream completed ──────────────────────────────────────────────────────

  Future<void> _onStreamDone(
    _ChatStreamDoneEvent event,
    Emitter<ChatState> emit,
  ) async {
    final cid = event.conversationId;
    // Ignore a done event from a stream that has since been superseded by a
    // newer send on the same conversation — its buffer/work belongs elsewhere.
    if (_streamGen[cid] != event.gen) return;
    final content = _buffers[cid]?.toString() ?? '';
    await _subs.remove(cid)?.cancel();
    _buffers.remove(cid);
    _repaintTimers.remove(cid)?.cancel();
    // NB: _streamGen[cid] is intentionally NOT removed — it must increase
    // monotonically so a later send never reuses a generation a still-alive
    // orphaned stream is checking against.

    // Persist the full response to ITS conversation — even if the user has
    // since moved on (it streamed to completion in the background).
    if (content.isNotEmpty) {
      await _savePartialMessage(
        SavePartialMessageParams(
          conversationId: cid,
          content: content,
          isPartial: false,
        ),
      );
    }

    // Reflect in the UI only if this is the conversation on screen.
    if (cid != state.conversationId) return;
    if (content.isEmpty) {
      emit(state.copyWith(status: ChatStatus.idle, streamingBuffer: ''));
      return;
    }

    final aiMsg = MessageEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      conversationId: cid,
      role: MessageRole.assistant,
      content: content,
      isPartial: false,
      createdAt: DateTime.now(),
    );

    emit(
      state.copyWith(
        status: ChatStatus.idle,
        messages: [aiMsg, ...state.messages],
        streamingBuffer: '',
      ),
    );
  }

  // ─── Stop / Pause generation ───────────────────────────────────────────────

  Future<void> _onStopGeneration(
    ChatStopGenerationEvent event,
    Emitter<ChatState> emit,
  ) async {
    // Stop only the conversation on screen; background responses keep going.
    final cid = state.conversationId;
    if (cid == null) {
      emit(state.copyWith(status: ChatStatus.idle, streamingBuffer: ''));
      return;
    }

    final partialContent = _buffers[cid]?.toString() ?? '';
    await _subs.remove(cid)?.cancel();
    _buffers.remove(cid);
    _repaintTimers.remove(cid)?.cancel();
    // _streamGen[cid] kept monotonic — see _onStreamDone. This is what makes a
    // post-stop send (the reported bug) immune to the stopped stream's leftover
    // tokens: the new send bumps the generation, so any late token/onDone from
    // the old stream is discarded instead of polluting the next reply.

    if (partialContent.isEmpty) {
      emit(state.copyWith(status: ChatStatus.idle, streamingBuffer: ''));
      return;
    }

    // Save whatever was streamed so far as a partial message
    await _savePartialMessage(
      SavePartialMessageParams(
        conversationId: cid,
        content: partialContent,
        isPartial: true,
      ),
    );

    final partialMsg = MessageEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      conversationId: cid,
      role: MessageRole.assistant,
      content: partialContent,
      isPartial: true,
      createdAt: DateTime.now(),
    );

    emit(
      state.copyWith(
        status: ChatStatus.idle,
        messages: [partialMsg, ...state.messages],
        streamingBuffer: '',
      ),
    );
  }

  // ─── Stream error ──────────────────────────────────────────────────────────

  Future<void> _onStreamError(
    _ChatStreamErrorEvent event,
    Emitter<ChatState> emit,
  ) async {
    final cid = event.conversationId;
    // Drop errors from a stream superseded by a newer send on the same cid.
    if (_streamGen[cid] != event.gen) return;
    final partial = _buffers[cid]?.toString() ?? '';
    await _subs.remove(cid)?.cancel();
    _buffers.remove(cid);
    _repaintTimers.remove(cid)?.cancel();
    // _streamGen[cid] kept monotonic — see _onStreamDone.

    // Persist whatever streamed before the error, on its own conversation.
    if (partial.isNotEmpty) {
      await _savePartialMessage(
        SavePartialMessageParams(
          conversationId: cid,
          content: partial,
          isPartial: true,
        ),
      );
    }

    // Surface the error only if this is the conversation on screen.
    if (cid != state.conversationId) return;

    // Keep whatever streamed before the drop VISIBLE — commit it as a partial
    // message (same as a manual Stop) so the text doesn't vanish, and the input
    // bar's stop button reverts to send. The SnackBar still explains what
    // happened. (Persisting it through a reload is best-effort via the save
    // above, which no-ops when offline — by design.)
    final messages = partial.isEmpty
        ? state.messages
        : <MessageEntity>[
            MessageEntity(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              conversationId: cid,
              role: MessageRole.assistant,
              content: partial,
              isPartial: true,
              createdAt: DateTime.now(),
            ),
            ...state.messages,
          ];

    emit(
      state.copyWith(
        status: ChatStatus.error,
        errorMessage: event.error,
        messages: messages,
        streamingBuffer: '',
      ),
    );
  }

  // ─── Load more messages (pagination) ──────────────────────────────────────

  Future<void> _onLoadMoreMessages(
    ChatLoadMoreMessagesEvent event,
    Emitter<ChatState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (conversationId == null ||
        !state.hasMoreMessages ||
        state.status == ChatStatus.loadingMore) {
      return;
    }

    emit(state.copyWith(status: ChatStatus.loadingMore));

    await _loadMessages(
      conversationId,
      page: state.currentPage + 1,
      emit: emit,
    );
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  Future<void> _loadMessages(
    String conversationId, {
    required int page,
    required Emitter<ChatState> emit,
  }) async {
    final result = await _getMessages(
      GetMessagesParams(
        conversationId: conversationId,
        page: page,
        limit: AppConstants.messagePageSize,
      ),
    );

    result.fold(
      (failure) {
        // Keep cached messages visible if a background revalidate fails;
        // only surface an error when nothing has been painted yet.
        if (state.messages.isEmpty) {
          emit(
            state.copyWith(
              status: ChatStatus.error,
              errorMessage: failure.message,
            ),
          );
        } else {
          emit(state.copyWith(status: ChatStatus.idle));
        }
      },
      (messages) => emit(
        state.copyWith(
          status: ChatStatus.idle,
          // Page 0 = revalidate (replace). Older pages append at the end,
          // which the reversed ListView renders at the top.
          messages: page == 0 ? messages : [...state.messages, ...messages],
          currentPage: page,
          hasMoreMessages: messages.length == AppConstants.messagePageSize,
        ),
      ),
    );
  }

  String _titleFromMessage(String message) {
    final trimmed = message.trim();
    if (trimmed.length <= 40) return trimmed;
    return '${trimmed.substring(0, 40)}…';
  }

  List<Map<String, String>> _buildHistory() {
    // state.messages already includes the just-sent user message (added
    // optimistically before this is called), newest-first. Reverse to
    // oldest→newest for the API. Do NOT re-append the new message — that
    // previously sent the final user turn to the model twice.
    // Exclude partial (mid-sentence, stopped/errored) assistant turns — feeding
    // a truncated reply back as context degrades the model's next response.
    // Cap to the most recent `maxHistoryMessages` (messages are newest-first, so
    // take() before reversing) to keep the request bounded; the system prompt is
    // added separately by the data source, so it's preserved either way.
    final reversed = state.messages
        .where((m) => !m.isPartial)
        .take(AppConstants.maxHistoryMessages)
        .toList()
        .reversed
        .toList();
    return reversed
        .map(
          (m) => {
            'role': m.role == MessageRole.user ? 'user' : 'assistant',
            'content': m.content,
          },
        )
        .toList();
  }

  @override
  ChatState? fromJson(Map<String, dynamic> json) => null;

  @override
  Map<String, dynamic>? toJson(ChatState state) => null;

  @override
  Future<void> close() async {
    // Leaving the chat screen entirely tears down this bloc, so background
    // responses can't finish here — persist whatever streamed so far as
    // partials (best-effort) so they aren't lost, then cancel.
    for (final entry in _buffers.entries) {
      final content = entry.value.toString();
      if (content.isNotEmpty) {
        await _savePartialMessage(
          SavePartialMessageParams(
            conversationId: entry.key,
            content: content,
            isPartial: true,
          ),
        );
      }
    }
    for (final sub in _subs.values) {
      await sub.cancel();
    }
    for (final timer in _repaintTimers.values) {
      timer.cancel();
    }
    _subs.clear();
    _buffers.clear();
    _repaintTimers.clear();
    _streamGen.clear();
    return super.close();
  }
}
