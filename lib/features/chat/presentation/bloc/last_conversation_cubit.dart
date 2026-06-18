import 'dart:async';

import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../auth/presentation/bloc/auth_bloc.dart';

/// Persists which conversation the user was last viewing so the app can resume
/// there on relaunch — independent of whether a draft exists. Holds a
/// conversation id, [ChatDraftCubit.newChatKey] for a fresh chat, or null when
/// the user is not in any conversation (e.g. sitting on Home, or signed out).
///
/// Cleared on sign-out so a different account on the same device can never be
/// routed into the previous user's conversation (see the router redirect).
@lazySingleton
class LastConversationCubit extends HydratedCubit<String?> {
  StreamSubscription<AuthState>? _authSub;

  LastConversationCubit(AuthBloc authBloc) : super(null) {
    // Mirror ConversationListBloc: drop the previous user's resume target the
    // moment they sign out, so the next account starts clean on Home.
    _authSub = authBloc.stream.listen((authState) {
      if (authState.status == AuthStatus.unauthenticated) reset();
    });
  }

  void set(String key) => emit(key);

  /// Forget the resume target (user left the chat, or signed out). Named
  /// `reset` rather than `clear` to avoid shadowing [HydratedMixin.clear],
  /// which wipes persisted storage.
  void reset() => emit(null);

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }

  @override
  String? fromJson(Map<String, dynamic> json) => json['id'] as String?;

  @override
  Map<String, dynamic>? toJson(String? state) => {'id': state};
}
