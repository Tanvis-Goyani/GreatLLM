part of 'chat_bloc.dart';

enum ChatStatus {
  idle,
  loading,
  streaming,
  loadingMore,
  error,
}

@freezed
abstract class ChatState with _$ChatState {
  const factory ChatState({
    @Default(ChatStatus.idle) ChatStatus status,
    @Default([]) List<MessageEntity> messages,
    @Default('') String streamingBuffer,
    String? conversationId,
    @Default(0) int currentPage,
    @Default(true) bool hasMoreMessages,
    String? errorMessage,
  }) = _ChatState;
}