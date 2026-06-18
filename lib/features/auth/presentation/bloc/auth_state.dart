part of 'auth_bloc.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

@freezed
class AuthState with _$AuthState {
  const factory AuthState.initial() = _Initial;
  const factory AuthState.loading() = _Loading;
  const factory AuthState.authenticated({required UserEntity user}) = _Authenticated;
  const factory AuthState.unauthenticated() = _Unauthenticated;
  const factory AuthState.error({required String message}) = _Error;
}

extension AuthStateX on AuthState {
  AuthStatus get status => when(
        initial: () => AuthStatus.initial,
        loading: () => AuthStatus.loading,
        authenticated: (_) => AuthStatus.authenticated,
        unauthenticated: () => AuthStatus.unauthenticated,
        error: (_) => AuthStatus.error,
      );

  UserEntity? get user => whenOrNull(authenticated: (user) => user);
  String? get errorMessage => whenOrNull(error: (msg) => msg);
}