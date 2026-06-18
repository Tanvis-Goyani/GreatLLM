import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:greatllm/features/chat/presentation/bloc/chat_draft_cubit.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mockito/mockito.dart';

import 'mocks.mocks.dart';

/// HydratedCubit reads [HydratedBloc.storage] on construction. Tests don't
/// touch disk, so back it with an in-memory stub.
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
  setUp(() => HydratedBloc.storage = _InMemoryStorage());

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

  ChatDraftCubit buildCubit() => ChatDraftCubit(buildAuth());

  group('saveDraft / getDraft', () {
    test('saves and reads a draft per conversation', () {
      final cubit = buildCubit()
        ..saveDraft('a', 'hi')
        ..saveDraft('b', 'now?');
      expect(cubit.getDraft('a'), 'hi');
      expect(cubit.getDraft('b'), 'now?');
    });

    test('returns empty string for an unknown conversation', () {
      expect(buildCubit().getDraft('missing'), '');
    });

    test('drops the entry when text is emptied', () {
      final cubit = buildCubit()..saveDraft('a', 'hi');
      cubit.saveDraft('a', '');
      expect(cubit.state.containsKey('a'), isFalse);
      expect(cubit.getDraft('a'), '');
    });
  });

  group('clearDraft', () {
    test('removes only the target draft', () {
      final cubit = buildCubit()
        ..saveDraft('a', 'hi')
        ..saveDraft('b', 'now?');
      cubit.clearDraft('a');
      expect(cubit.getDraft('a'), '');
      expect(cubit.getDraft('b'), 'now?');
    });
  });

  group('sign-out (F1: no cross-user leak)', () {
    test('drops all drafts when auth becomes unauthenticated', () async {
      when(signOut(any)).thenAnswer((_) async => const Right(unit));
      final auth = buildAuth();
      final cubit = ChatDraftCubit(auth)
        ..saveDraft('a', 'hi')
        ..saveDraft('b', 'now?');

      auth.add(const AuthSignOutEvent());
      await auth.stream.firstWhere(
        (s) => s.status == AuthStatus.unauthenticated,
      );
      await Future<void>.delayed(Duration.zero); // let the cubit listener run

      expect(cubit.state, isEmpty);
    });
  });
}
