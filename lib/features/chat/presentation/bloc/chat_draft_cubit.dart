import 'dart:async';

import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../auth/presentation/bloc/auth_bloc.dart';

@lazySingleton
class ChatDraftCubit extends HydratedCubit<Map<String, String>> {
  static const newChatKey = 'new_chat';

  StreamSubscription<AuthState>? _authSub;

  ChatDraftCubit(AuthBloc authBloc) : super(const {}) {
    // Drop every draft the moment the user signs out, so a different account on
    // the same device can never see the previous user's unsent text (the Hive
    // caches are already wiped by AuthLocalDataSource.clearAllCache on logout;
    // this closes the same gap for drafts, which live in a separate box).
    _authSub = authBloc.stream.listen((authState) {
      if (authState.status == AuthStatus.unauthenticated && state.isNotEmpty) {
        emit(const {});
      }
    });
  }

  void saveDraft(String conversationId, String text) {
    // Drop empty drafts so a cleared input leaves no stale entry behind.
    final next = Map.of(state)..remove(conversationId);
    if (text.isNotEmpty) next[conversationId] = text;
    emit(next);
  }

  void clearDraft(String conversationId) {
    emit(Map.of(state)..remove(conversationId));
  }

  String getDraft(String conversationId) => state[conversationId] ?? '';

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }

  @override
  Map<String, String>? fromJson(Map<String, dynamic> json) {
    try {
      return json.map((k, v) => MapEntry(k, v as String));
    } catch (_) {
      return null;
    }
  }

  @override
  Map<String, dynamic>? toJson(Map<String, String> state) {
    return Map<String, dynamic>.from(state);
  }
}
