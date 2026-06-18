import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:greatllm/features/chat/presentation/bloc/last_conversation_cubit.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mockito/mockito.dart';

import 'mocks.mocks.dart';

/// Shared in-memory storage so a second cubit instance can hydrate what the
/// first persisted (mirrors a relaunch).
late Map<String, dynamic> _store;

class _InMemoryStorage implements Storage {
  @override
  dynamic read(String key) => _store[key];
  @override
  Future<void> write(String key, dynamic value) async => _store[key] = value;
  @override
  Future<void> delete(String key) async => _store.remove(key);
  @override
  Future<void> clear() async => _store.clear();
  @override
  Future<void> close() async {}
}

void main() {
  setUp(() {
    _store = <String, dynamic>{};
    HydratedBloc.storage = _InMemoryStorage();
  });

  late MockSignInUseCase signIn;
  late MockSignUpUseCase signUp;
  late MockSignOutUseCase signOut;
  late MockGetCachedUserUseCase getCachedUser;

  setUp(() {
    signIn = MockSignInUseCase();
    signUp = MockSignUpUseCase();
    signOut = MockSignOutUseCase();
    getCachedUser = MockGetCachedUserUseCase();
  });

  AuthBloc buildAuth() => AuthBloc(
    signIn: signIn,
    signUp: signUp,
    signOut: signOut,
    getCachedUser: getCachedUser,
  );

  test('starts null', () {
    expect(LastConversationCubit(buildAuth()).state, isNull);
  });

  test('set then reset', () {
    final cubit = LastConversationCubit(buildAuth())..set('conv1');
    expect(cubit.state, 'conv1');
    cubit.reset();
    expect(cubit.state, isNull);
  });

  test('persists across instances (survives a relaunch)', () async {
    LastConversationCubit(buildAuth()).set('conv1');
    await Future<void>.delayed(Duration.zero); // allow async write

    // A fresh instance over the same storage = a relaunch.
    expect(LastConversationCubit(buildAuth()).state, 'conv1');
  });

  test('clears to null on sign-out (F1)', () async {
    when(signOut(any)).thenAnswer((_) async => const Right(unit));
    final auth = buildAuth();
    final cubit = LastConversationCubit(auth)..set('conv1');

    auth.add(const AuthSignOutEvent());
    await auth.stream.firstWhere((s) => s.status == AuthStatus.unauthenticated);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state, isNull);
  });
}
