import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/core/error/failures.dart';
import 'package:greatllm/features/auth/domain/entities/user_entity.dart';
import 'package:greatllm/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mockito/mockito.dart';

import 'mocks.mocks.dart';

/// AuthBloc extends HydratedBloc, which reads [HydratedBloc.storage] on
/// construction. Tests don't touch disk, so back it with an in-memory stub.
class _InMemoryStorage implements Storage {
  final _map = <String, dynamic>{};
  @override
  dynamic read(String key) => _map[key];
  @override
  Future<void> write(String key, dynamic value) async => _map[key] = value;
  @override
  Future<void> delete(String key) async => _map.remove(key);
  @override
  Future<void> clear() async => _map.clear();
  @override
  Future<void> close() async {}
}

void main() {
  // Fresh storage per test: AuthBloc persists authenticated state via toJson, so
  // a shared instance would let one test's state hydrate into the next.
  setUp(() => HydratedBloc.storage = _InMemoryStorage());
  late MockSignInUseCase signIn;
  late MockSignUpUseCase signUp;
  late MockSignOutUseCase signOut;
  late MockGetCachedUserUseCase getCachedUser;

  final tUser = UserEntity(
    id: 'u1',
    email: 'aman@example.com',
    displayName: 'Aman',
    createdAt: DateTime(2024, 1, 1),
  );

  AuthBloc buildBloc() => AuthBloc(
    signIn: signIn,
    signUp: signUp,
    signOut: signOut,
    getCachedUser: getCachedUser,
  );

  setUp(() {
    signIn = MockSignInUseCase();
    signUp = MockSignUpUseCase();
    signOut = MockSignOutUseCase();
    getCachedUser = MockGetCachedUserUseCase();
  });

  group('AuthCheckStatusEvent', () {
    blocTest<AuthBloc, AuthState>(
      'emits [loading, authenticated] when a cached user exists',
      setUp: () => when(getCachedUser(any)).thenAnswer((_) async => Right(tUser)),
      build: buildBloc,
      act: (bloc) => bloc.add(const AuthCheckStatusEvent()),
      expect: () => [
        const AuthState.loading(),
        AuthState.authenticated(user: tUser),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits [loading, unauthenticated] when no cached user',
      setUp: () =>
          when(getCachedUser(any)).thenAnswer((_) async => const Right(null)),
      build: buildBloc,
      act: (bloc) => bloc.add(const AuthCheckStatusEvent()),
      expect: () => [
        const AuthState.loading(),
        const AuthState.unauthenticated(),
      ],
    );
  });

  group('AuthSignInEvent', () {
    blocTest<AuthBloc, AuthState>(
      'emits [loading, authenticated] on success',
      setUp: () => when(signIn(any)).thenAnswer((_) async => Right(tUser)),
      build: buildBloc,
      act: (bloc) => bloc.add(
        const AuthSignInEvent(email: 'aman@example.com', password: 'secret1'),
      ),
      expect: () => [
        const AuthState.loading(),
        AuthState.authenticated(user: tUser),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits [loading, error] on failure',
      setUp: () => when(
        signIn(any),
      ).thenAnswer((_) async => const Left(AuthFailure('Invalid credentials'))),
      build: buildBloc,
      act: (bloc) => bloc.add(
        const AuthSignInEvent(email: 'aman@example.com', password: 'wrong'),
      ),
      expect: () => [
        const AuthState.loading(),
        const AuthState.error(message: 'Invalid credentials'),
      ],
    );
  });

  group('AuthSignOutEvent', () {
    blocTest<AuthBloc, AuthState>(
      'emits [loading, unauthenticated] on success',
      setUp: () =>
          when(signOut(any)).thenAnswer((_) async => const Right(unit)),
      build: buildBloc,
      act: (bloc) => bloc.add(const AuthSignOutEvent()),
      expect: () => [
        const AuthState.loading(),
        const AuthState.unauthenticated(),
      ],
    );
  });
}
