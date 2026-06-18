import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/usecases/chat_usecases.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

part 'conversation_list_event_state.dart';

@injectable
class ConversationListBloc
    extends HydratedBloc<ConversationListEvent, ConversationListState> {
  final GetConversationsUseCase _getConversations;
  final GetCachedConversationsUseCase _getCachedConversations;
  final AuthBloc _authBloc;
  StreamSubscription<AuthState>? _authSub;

  ConversationListBloc({
    required GetConversationsUseCase getConversations,
    required GetCachedConversationsUseCase getCachedConversations,
    required AuthBloc authBloc,
  }) : _getConversations = getConversations,
       _getCachedConversations = getCachedConversations,
       _authBloc = authBloc,
       super(const ConversationListState()) {
    on<ConversationListFetchEvent>(_onFetch);
    on<ConversationListRefreshEvent>(_onRefresh);
    on<ConversationListResetEvent>(_onReset);

    // Auto-load the moment the user is authenticated. This is the reliable fix
    // for the cold-start race: the list may be built BEFORE auto-login resolves
    // (so the first fetch sees a null user and bails) — this guarantees a fetch
    // once the user exists, independent of the PagingController's timing.
    if (_authBloc.state.user != null) {
      add(const ConversationListFetchEvent(page: 0));
    }
    _authSub = _authBloc.stream.listen((authState) {
      switch (authState.status) {
        case AuthStatus.authenticated:
          add(const ConversationListFetchEvent(page: 0));
        case AuthStatus.unauthenticated:
          // Sign-out: drop the previous user's list so the next account can't
          // momentarily see it.
          add(const ConversationListResetEvent());
        default:
          break;
      }
    });
  }

  void _onReset(
    ConversationListResetEvent event,
    Emitter<ConversationListState> emit,
  ) {
    emit(const ConversationListState());
  }

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }

  Future<void> _onFetch(
    ConversationListFetchEvent event,
    Emitter<ConversationListState> emit,
  ) async {
    final user = _authBloc.state.user;
    if (user == null) return;

    // ── Page 0: paint from Hive instantly, then revalidate from Supabase ──
    var paintedCache = false;
    if (event.page == 0) {
      final cached = await _getCachedConversations(
        GetCachedConversationsParams(
          userId: user.id,
          limit: AppConstants.conversationPageSize,
        ),
      );
      cached.fold((_) {}, (items) {
        if (items.isNotEmpty) {
          paintedCache = true;
          emit(
            state.copyWith(
              status: ConversationListStatus.loaded,
              newItems: items,
              currentPage: 0,
              isLastPage: items.length < AppConstants.conversationPageSize,
            ),
          );
        } else {
          emit(state.copyWith(status: ConversationListStatus.loading));
        }
      });
    }

    final result = await _getConversations(
      GetConversationsParams(
        userId: user.id,
        page: event.page,
        limit: AppConstants.conversationPageSize,
      ),
    );

    result.fold(
      (failure) {
        // Keep the cached list visible if a background revalidate fails;
        // only surface an error when nothing has been painted yet.
        if (!paintedCache) {
          emit(
            state.copyWith(
              status: ConversationListStatus.error,
              errorMessage: failure.message,
            ),
          );
        }
      },
      (conversations) => emit(
        state.copyWith(
          status: ConversationListStatus.loaded,
          newItems: conversations,
          currentPage: event.page,
          isLastPage: conversations.length < AppConstants.conversationPageSize,
        ),
      ),
    );
  }

  Future<void> _onRefresh(
    ConversationListRefreshEvent event,
    Emitter<ConversationListState> emit,
  ) async {
    emit(const ConversationListState());
    add(const ConversationListFetchEvent(page: 0));
  }

  @override
  ConversationListState? fromJson(Map<String, dynamic> json) {
    try {
      return ConversationListState(
        currentPage: json['currentPage'] as int,
        isLastPage: json['isLastPage'] as bool,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Map<String, dynamic>? toJson(ConversationListState state) {
    return {
      'currentPage': state.currentPage,
      'isLastPage': state.isLastPage,
    };
  }
}
