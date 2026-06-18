import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/core/error/exceptions.dart';
import 'package:greatllm/features/chat/data/models/conversation_model.dart';
import 'package:greatllm/features/chat/data/models/message_model.dart';
import 'package:greatllm/features/chat/data/repositories/chat_repository_impl.dart';
import 'package:greatllm/features/chat/domain/entities/chat_entities.dart';
import 'package:mockito/mockito.dart';

import 'mocks.mocks.dart';

void main() {
  late MockChatRemoteDataSource remote;
  late MockChatLocalDataSource local;
  late MockOpenAIDataSource openAI;
  late MockTtsDataSource tts;
  late MockNetworkInfo network;
  late ChatRepositoryImpl repo;

  final tConversation = ConversationModel(
    id: 'c1',
    userId: 'u1',
    title: 'Hello',
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 2),
  );
  final tMessage = MessageModel(
    id: 'm1',
    conversationId: 'c1',
    role: 'user',
    content: 'hi',
    isPartial: false,
    createdAt: DateTime(2024, 1, 1),
  );

  setUp(() {
    remote = MockChatRemoteDataSource();
    local = MockChatLocalDataSource();
    openAI = MockOpenAIDataSource();
    tts = MockTtsDataSource();
    network = MockNetworkInfo();
    repo = ChatRepositoryImpl(remote, local, openAI, tts, network);
    // Keep the background message prefetch a no-op in the online path.
    when(
      local.getCachedMessages(
        conversationId: anyNamed('conversationId'),
        page: anyNamed('page'),
        limit: anyNamed('limit'),
      ),
    ).thenAnswer((_) async => [tMessage]);
  });

  group('getConversations', () {
    test('offline → serves cache and never hits remote', () async {
      when(network.isConnected).thenAnswer((_) async => false);
      when(
        local.getCachedConversations(
          userId: anyNamed('userId'),
          page: anyNamed('page'),
          limit: anyNamed('limit'),
        ),
      ).thenAnswer((_) async => [tConversation]);

      final result = await repo.getConversations(
        userId: 'u1',
        page: 0,
        limit: 15,
      );

      expect(result.isRight(), isTrue);
      expect(result.getOrElse(() => []).length, 1);
      verifyNever(
        remote.getConversations(
          userId: anyNamed('userId'),
          page: anyNamed('page'),
          limit: anyNamed('limit'),
        ),
      );
    });

    test('online → fetches remote and writes through to cache', () async {
      when(network.isConnected).thenAnswer((_) async => true);
      when(
        remote.getConversations(
          userId: anyNamed('userId'),
          page: anyNamed('page'),
          limit: anyNamed('limit'),
        ),
      ).thenAnswer((_) async => [tConversation]);
      when(local.cacheConversations(any)).thenAnswer((_) async {});

      final result = await repo.getConversations(
        userId: 'u1',
        page: 0,
        limit: 15,
      );

      expect(result.isRight(), isTrue);
      verify(local.cacheConversations(any)).called(1);
    });

    test('online remote failure → falls back to cache', () async {
      when(network.isConnected).thenAnswer((_) async => true);
      when(
        remote.getConversations(
          userId: anyNamed('userId'),
          page: anyNamed('page'),
          limit: anyNamed('limit'),
        ),
      ).thenThrow(const ServerException('boom'));
      when(
        local.getCachedConversations(
          userId: anyNamed('userId'),
          page: anyNamed('page'),
          limit: anyNamed('limit'),
        ),
      ).thenAnswer((_) async => [tConversation]);

      final result = await repo.getConversations(
        userId: 'u1',
        page: 0,
        limit: 15,
      );

      expect(result.isRight(), isTrue);
      expect(result.getOrElse(() => []).length, 1);
    });
  });

  group('saveMessage', () {
    test('caches the message and bumps conversation recency', () async {
      when(
        remote.saveMessage(
          conversationId: anyNamed('conversationId'),
          role: anyNamed('role'),
          content: anyNamed('content'),
          isPartial: anyNamed('isPartial'),
        ),
      ).thenAnswer((_) async => tMessage);
      when(
        local.cacheMessages(
          conversationId: anyNamed('conversationId'),
          messages: anyNamed('messages'),
        ),
      ).thenAnswer((_) async {});
      when(local.touchConversation(any)).thenAnswer((_) async {});

      final result = await repo.saveMessage(
        conversationId: 'c1',
        role: MessageRole.user,
        content: 'hi',
      );

      expect(result.isRight(), isTrue);
      verify(local.touchConversation('c1')).called(1);
    });
  });

  group('synthesizeSpeechStream', () {
    test('offline → stream emits error, never calls TTS', () async {
      when(network.isConnected).thenAnswer((_) async => false);

      await expectLater(
        repo.synthesizeSpeechStream(text: 'hello'),
        emitsError(isA<ServerException>()),
      );
      verifyNever(tts.synthesize(any));
    });

    test('online → yields the synthesized audio bytes', () async {
      final audio = Uint8List.fromList([1, 2, 3, 4]);
      when(network.isConnected).thenAnswer((_) async => true);
      when(tts.synthesize(any)).thenAnswer((_) => Stream.value(audio));

      final out = await repo.synthesizeSpeechStream(text: 'hello').toList();

      expect(out.single, audio);
    });

    test('TTS error → stream propagates the error', () async {
      when(network.isConnected).thenAnswer((_) async => true);
      when(tts.synthesize(any)).thenAnswer(
        (_) => Stream<Uint8List>.error(const ServerException('tts down')),
      );

      await expectLater(
        repo.synthesizeSpeechStream(text: 'hello'),
        emitsError(isA<ServerException>()),
      );
    });
  });
}
