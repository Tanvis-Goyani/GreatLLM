part of 'chat_bloc.dart';

sealed class ChatEvent extends Equatable {
  const ChatEvent();
  @override
  List<Object?> get props => [];
}

final class ChatInitEvent extends ChatEvent {
  final String? conversationId;
  const ChatInitEvent({this.conversationId});
  @override
  List<Object?> get props => [conversationId];
}

final class ChatSendMessageEvent extends ChatEvent {
  final String message;
  final String userId;
  const ChatSendMessageEvent({required this.message, required this.userId});
  @override
  List<Object> get props => [message, userId];
}

final class ChatStopGenerationEvent extends ChatEvent {
  const ChatStopGenerationEvent();
}

final class ChatLoadMoreMessagesEvent extends ChatEvent {
  const ChatLoadMoreMessagesEvent();
}

// Internal events — proxied from a stream subscription. Each carries the
// conversationId it belongs to, so a response that streams in the background
// (after the user started a new chat or opened another) is attributed to the
// RIGHT conversation, never the one currently on screen.
final class _ChatStreamTokenEvent extends ChatEvent {
  final String conversationId;
  const _ChatStreamTokenEvent({required this.conversationId});
  @override
  List<Object> get props => [conversationId];
}

final class _ChatStreamDoneEvent extends ChatEvent {
  final String conversationId;
  // Generation of the stream that fired this event. A new send for the same
  // conversation bumps the generation; a stale (orphaned) stream's onDone is
  // ignored so it can't clobber the reply now streaming on the same cid.
  final int gen;
  const _ChatStreamDoneEvent({required this.conversationId, required this.gen});
  @override
  List<Object> get props => [conversationId, gen];
}

final class _ChatStreamErrorEvent extends ChatEvent {
  final String conversationId;
  final String error;
  // See [_ChatStreamDoneEvent.gen]: discards errors from a superseded stream.
  final int gen;
  const _ChatStreamErrorEvent({
    required this.conversationId,
    required this.error,
    required this.gen,
  });
  @override
  List<Object> get props => [conversationId, error, gen];
}
