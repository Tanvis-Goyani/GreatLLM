import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/usecases/auth_usecases.dart';

part 'auth_event.dart';
part 'auth_state.dart';
part 'auth_bloc.freezed.dart';

// ─── AuthBloc ────────────────────────────────────────────────────────────────
// Registered as a singleton (not a factory) so every consumer — the root
// BlocProvider AND cross-bloc dependents like ConversationListBloc — share the
// SAME authenticated instance. As a factory, dependents would get a fresh,
// logged-out AuthBloc whose state.user is always null.

@lazySingleton
class AuthBloc extends HydratedBloc<AuthEvent, AuthState> {
  final SignInUseCase _signIn;
  final SignUpUseCase _signUp;
  final SignOutUseCase _signOut;
  final GetCachedUserUseCase _getCachedUser;

  AuthBloc({
    required SignInUseCase signIn,
    required SignUpUseCase signUp,
    required SignOutUseCase signOut,
    required GetCachedUserUseCase getCachedUser,
  })  : _signIn = signIn,
        _signUp = signUp,
        _signOut = signOut,
        _getCachedUser = getCachedUser,
        super(const AuthState.initial()) {
    on<AuthCheckStatusEvent>(_onCheckStatus);
    on<AuthSignInEvent>(_onSignIn);
    on<AuthSignUpEvent>(_onSignUp);
    on<AuthSignOutEvent>(_onSignOut);
  }

  Future<void> _onCheckStatus(
    AuthCheckStatusEvent event,
    Emitter<AuthState> emit,
  ) async {
    // HydratedBloc may have already restored authenticated state. Emitting
    // loading here would pull the router back to splash, causing a double flash.
    // Skip loading when already authenticated; check still runs in background.
    if (state.status != AuthStatus.authenticated) {
      emit(const AuthState.loading());
    }
    final result = await _getCachedUser(const NoParams());
    result.fold(
      (failure) => emit(const AuthState.unauthenticated()),
      (user) {
        if (user != null) {
          emit(AuthState.authenticated(user: user));
        } else {
          emit(const AuthState.unauthenticated());
        }
      },
    );
  }

  Future<void> _onSignIn(
    AuthSignInEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    final result = await _signIn(
      SignInParams(email: event.email, password: event.password),
    );
    result.fold(
      (failure) => emit(AuthState.error(message: failure.message)),
      (user) => emit(AuthState.authenticated(user: user)),
    );
  }

  Future<void> _onSignUp(
    AuthSignUpEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    final result = await _signUp(
      SignUpParams(
        name: event.name,
        email: event.email,
        password: event.password,
      ),
    );
    result.fold(
      (failure) => emit(AuthState.error(message: failure.message)),
      (user) => emit(AuthState.authenticated(user: user)),
    );
  }

  Future<void> _onSignOut(
    AuthSignOutEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    final result = await _signOut(const NoParams());
    result.fold(
      (failure) => emit(AuthState.error(message: failure.message)),
      (_) => emit(const AuthState.unauthenticated()),
    );
  }

  @override
  AuthState? fromJson(Map<String, dynamic> json) {
    try {
      if (json['status'] != 'authenticated') return null;
      return AuthState.authenticated(
        user: UserEntity(
          id: json['userId'] as String,
          email: json['email'] as String,
          displayName: json['displayName'] as String?,
          createdAt: DateTime.parse(json['createdAt'] as String),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Map<String, dynamic>? toJson(AuthState state) {
    return state.whenOrNull(
      authenticated: (user) => {
        'status': 'authenticated',
        'userId': user.id,
        'email': user.email,
        'displayName': user.displayName,
        'createdAt': user.createdAt.toIso8601String(),
      },
    );
  }
}