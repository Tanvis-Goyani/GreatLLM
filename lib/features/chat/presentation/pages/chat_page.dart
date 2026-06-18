import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/loaders.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../injection/injection.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_draft_cubit.dart';
import '../bloc/last_conversation_cubit.dart';
import '../bloc/speech_cubit.dart';
import '../widgets/chat_widgets.dart';

class ChatPage extends StatelessWidget {
  final String? initialConversationId;

  const ChatPage({super.key, this.initialConversationId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => getIt<ChatBloc>()
            ..add(ChatInitEvent(conversationId: initialConversationId)),
        ),
        // Voice playback for assistant replies — scoped to (and disposed with)
        // the chat page, so the audio player is torn down on exit.
        BlocProvider(create: (_) => getIt<SpeechCubit>()),
      ],
      child: _ChatView(initialConversationId: initialConversationId),
    );
  }
}

class _ChatView extends StatefulWidget {
  final String? initialConversationId;
  const _ChatView({this.initialConversationId});

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  String? _currentConversationId;
  late final ScrollController _scrollController;
  late final TextEditingController _inputController;
  late final FocusNode _inputFocus;

  @override
  void initState() {
    super.initState();
    _currentConversationId = widget.initialConversationId ?? ChatDraftCubit.newChatKey;
    _scrollController = ScrollController()..addListener(_onScroll);
    _inputController = TextEditingController();
    _inputFocus = FocusNode();
    _inputController.addListener(_onInputChanged);

    // Gentle, intentional keyboard reveal on a fresh chat — not an instant
    // jarring pop. Waits ~2.4s, then the keyboard slides up smoothly.
    if (widget.initialConversationId == null) {
      Future<void>.delayed(const Duration(milliseconds: 2400), () {
        if (mounted) _inputFocus.requestFocus();
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = widget.initialConversationId ?? ChatDraftCubit.newChatKey;
      final draft = context.read<ChatDraftCubit>().getDraft(key);
      if (draft.isNotEmpty) _inputController.text = draft;
      // Mark this conversation as the resume target so a relaunch reopens it.
      context.read<LastConversationCubit>().set(key);
    });
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<ChatBloc>().add(const ChatLoadMoreMessagesEvent());
    }
  }

  void _onInputChanged() {
    if (_currentConversationId != null) {
      context.read<ChatDraftCubit>().saveDraft(
        _currentConversationId!,
        _inputController.text,
      );
    }
  }

  @override
  void dispose() {
    // Leaving the chat screen (back to Home) clears the resume target — but
    // dispose does NOT run on a crash/OS-kill, so an unexpected exit still
    // resumes this conversation on relaunch. Read the cubit before the first
    // await/teardown; it's a getIt singleton so it outlives this widget.
    getIt<LastConversationCubit>().reset();
    _inputController.removeListener(_onInputChanged);
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = context.read<AuthBloc>().state.user;

    return Scaffold(
      backgroundColor: c.background,
      drawer: const ChatDrawer(),
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Text(AppStrings.appName, style: AppTypography.title(c.textPrimary)),
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<ChatBloc, ChatState>(
            listenWhen: (prev, curr) => prev.conversationId != curr.conversationId,
            listener: (context, state) {
              if (state.conversationId == null) {
                context.read<ChatDraftCubit>().clearDraft(ChatDraftCubit.newChatKey);
              }
              final key = state.conversationId ?? ChatDraftCubit.newChatKey;
              // Update _currentConversationId FIRST so _onInputChanged saves
              // under the new key, then reload this conversation's own draft
              // (or clear the box) so switching never leaves stale text behind.
              _currentConversationId = key;
              final draft = context.read<ChatDraftCubit>().getDraft(key);
              if (_inputController.text != draft) _inputController.text = draft;
              // Switching conversations updates the resume target too.
              context.read<LastConversationCubit>().set(key);
            },
          ),
          BlocListener<ChatBloc, ChatState>(
            listenWhen: (prev, curr) =>
                curr.status == ChatStatus.error &&
                curr.errorMessage != null &&
                prev.errorMessage != curr.errorMessage,
            listener: (context, state) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
            },
          ),
          BlocListener<SpeechCubit, SpeechState>(
            listenWhen: (prev, curr) =>
                curr.errorMessage != null &&
                prev.errorMessage != curr.errorMessage,
            listener: (context, state) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
            },
          ),
        ],
        child: Column(
          children: [
            Expanded(
              child: BlocBuilder<ChatBloc, ChatState>(
                // Mid-stream token updates only change [streamingBuffer]; the
                // committed message list is unchanged. Skip rebuilding the whole
                // ListView (and re-parsing every bubble's markdown) on each token
                // — the live row self-subscribes below. Rebuild only when the
                // status, the message list, or the streaming on/off state flips.
                buildWhen: (prev, curr) =>
                    prev.status != curr.status ||
                    prev.messages != curr.messages ||
                    prev.streamingBuffer.isEmpty != curr.streamingBuffer.isEmpty,
                builder: (context, state) => _MessageList(
                  state: state,
                  scrollController: _scrollController,
                  userName: user?.displayName,
                ),
              ),
            ),
            BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) => ChatInputBar(
                controller: _inputController,
                focusNode: _inputFocus,
                isStreaming: state.status == ChatStatus.streaming,
                isLoading: state.status == ChatStatus.loading,
                onSend: (message) {
                  if (user == null) return;
                  _inputController.clear();
                  final cid = _currentConversationId;
                  if (cid != null) context.read<ChatDraftCubit>().clearDraft(cid);
                  context.read<ChatBloc>().add(
                    ChatSendMessageEvent(message: message, userId: user.id),
                  );
                },
                onStop: () =>
                    context.read<ChatBloc>().add(const ChatStopGenerationEvent()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  final ChatState state;
  final ScrollController scrollController;
  final String? userName;

  const _MessageList({
    required this.state,
    required this.scrollController,
    required this.userName,
  });

  @override
  Widget build(BuildContext context) {
    if (state.status == ChatStatus.loading && state.messages.isEmpty) {
      return const CenteredLoader();
    }

    if (state.messages.isEmpty && state.streamingBuffer.isEmpty) {
      return _EmptyState(userName: userName);
    }

    final hasStreaming = state.streamingBuffer.isNotEmpty;
    final loadingMore = state.status == ChatStatus.loadingMore;

    return ListView.builder(
      controller: scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      itemCount: state.messages.length +
          (hasStreaming ? 1 : 0) +
          (loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (loadingMore &&
            index == state.messages.length + (hasStreaming ? 1 : 0)) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: CenteredLoader(),
          );
        }
        if (hasStreaming && index == 0) {
          return const _LiveStreamingRow();
        }
        final msgIndex = hasStreaming ? index - 1 : index;
        return MessageBubble(message: state.messages[msgIndex]);
      },
    );
  }
}

/// The live assistant row. Subscribes to ONLY [ChatState.streamingBuffer] so
/// each token repaints this single widget — not the sibling message bubbles.
class _LiveStreamingRow extends StatelessWidget {
  const _LiveStreamingRow();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<ChatBloc, ChatState, String>(
      selector: (state) => state.streamingBuffer,
      builder: (context, buffer) => StreamingTextWidget(text: buffer),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String? userName;
  const _EmptyState({required this.userName});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final greeting = userName == null || userName!.isEmpty
        ? AppStrings.howCanIHelp
        : AppStrings.howCanIHelpNamed(userName!.split(' ').first);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeSlideIn(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border),
                ),
                child: Icon(Icons.bolt_rounded, color: c.textPrimary, size: 30),
              ),
            ),
            const SizedBox(height: 20),
            FadeSlideIn(
              delay: AppMotion.fast,
              child: Text(
                greeting,
                textAlign: TextAlign.center,
                style: AppTypography.heading(c.textPrimary),
              ),
            ),
            const SizedBox(height: 8),
            FadeSlideIn(
              delay: const Duration(milliseconds: 140),
              child: Text(
                AppStrings.emptyChatSubtitle,
                textAlign: TextAlign.center,
                style: AppTypography.body(c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
