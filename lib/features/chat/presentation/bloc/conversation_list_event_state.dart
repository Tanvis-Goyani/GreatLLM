part of 'conversation_list_bloc.dart';

// ─── Events ───────────────────────────────────────────────────────────────────

sealed class ConversationListEvent extends Equatable {
  const ConversationListEvent();
  @override
  List<Object?> get props => [];
}

final class ConversationListFetchEvent extends ConversationListEvent {
  final int page;
  const ConversationListFetchEvent({required this.page});
  @override
  List<Object> get props => [page];
}

final class ConversationListRefreshEvent extends ConversationListEvent {
  const ConversationListRefreshEvent();
}

/// Clears the list back to its empty initial state (used on sign-out so a
/// different account never briefly sees the previous user's conversations).
final class ConversationListResetEvent extends ConversationListEvent {
  const ConversationListResetEvent();
}

// ─── State ────────────────────────────────────────────────────────────────────

enum ConversationListStatus { idle, loading, loaded, error }

class ConversationListState extends Equatable {
  final ConversationListStatus status;
  final List<ConversationEntity> newItems;
  final int currentPage;
  final bool isLastPage;
  final String? errorMessage;

  const ConversationListState({
    this.status = ConversationListStatus.idle,
    this.newItems = const [],
    this.currentPage = 0,
    this.isLastPage = false,
    this.errorMessage,
  });

  ConversationListState copyWith({
    ConversationListStatus? status,
    List<ConversationEntity>? newItems,
    int? currentPage,
    bool? isLastPage,
    String? errorMessage,
  }) => ConversationListState(
    status: status ?? this.status,
    newItems: newItems ?? this.newItems,
    currentPage: currentPage ?? this.currentPage,
    isLastPage: isLastPage ?? this.isLastPage,
    errorMessage: errorMessage ?? this.errorMessage,
  );

  @override
  List<Object?> get props => [
    status,
    newItems,
    currentPage,
    isLastPage,
    errorMessage,
  ];
}
