import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/features/chat/presentation/bloc/chat_bloc.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mockito/mockito.dart';

import 'mocks.mocks.dart';

/// ChatBloc extends HydratedBloc, which reads [HydratedBloc.storage] on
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
  setUp(() => HydratedBloc.storage = _InMemoryStorage());

  late MockSendMessageUseCase sendMessage;
  late MockSavePartialMessageUseCase savePartialMessage;
  late MockGetMessagesUseCase getMessages;
  late MockGetCachedMessagesUseCase getCachedMessages;
  late MockCreateConversationUseCase createConversation;

  setUp(() {
    sendMessage = MockSendMessageUseCase();
    savePartialMessage = MockSavePartialMessageUseCase();
    getMessages = MockGetMessagesUseCase();
    getCachedMessages = MockGetCachedMessagesUseCase();
    createConversation = MockCreateConversationUseCase();
  });

  ChatBloc buildBloc() => ChatBloc(
    sendMessage: sendMessage,
    savePartialMessage: savePartialMessage,
    getMessages: getMessages,
    getCachedMessages: getCachedMessages,
    createConversation: createConversation,
  );

  group('ChatLoadMoreMessagesEvent', () {
    // Regression: the initial ChatState has conversationId == null and
    // hasMoreMessages == true (its default). Before the null guard, paginating
    // here dereferenced `state.conversationId!` and threw. It must now no-op.
    blocTest<ChatBloc, ChatState>(
      'no-ops (no crash, no fetch) when conversationId is null',
      build: buildBloc,
      act: (bloc) => bloc.add(const ChatLoadMoreMessagesEvent()),
      expect: () => <ChatState>[],
      verify: (_) => verifyNever(getMessages.call(any)),
    );
  });
}
