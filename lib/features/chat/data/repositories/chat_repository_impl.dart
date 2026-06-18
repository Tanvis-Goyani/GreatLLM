import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_data_sources.dart';
import '../datasources/groq_tts_data_sources.dart';
import '../datasources/openai_data_sources.dart';
import '../models/conversation_model.dart';

@LazySingleton(as: ChatRepository)
class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDataSource _remote;
  final ChatLocalDataSource _local;
  final OpenAIDataSource _openAI;
  final TtsDataSource _tts;
  final NetworkInfo _network;

  ChatRepositoryImpl(
    this._remote,
    this._local,
    this._openAI,
    this._tts,
    this._network,
  );

  @override
  Future<Either<Failure, ConversationEntity>> createConversation({
    required String userId,
    required String title,
  }) async {
    // A new conversation can't be created offline (it lives in Supabase first).
    if (!await _network.isConnected) {
      return const Left(NetworkFailure(AppStrings.offlineNewChat));
    }
    try {
      final model = await _remote.createConversation(
        userId: userId,
        title: title,
      );
      await _local.cacheConversations([model]);
      return Right(model.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<ConversationEntity>>> getConversations({
    required String userId,
    required int page,
    required int limit,
  }) async {
    // Offline: don't wait for a doomed network call — serve cache directly.
    if (!await _network.isConnected) {
      try {
        final cached = await _local.getCachedConversations(
          userId: userId,
          page: page,
          limit: limit,
        );
        return Right(cached.map((m) => m.toEntity()).toList());
      } on CacheException {
        return const Left(NetworkFailure());
      }
    }
    try {
      final models = await _remote.getConversations(
        userId: userId,
        page: page,
        limit: limit,
      );
      await _local.cacheConversations(models);
      // Background: pre-cache each conversation's latest messages so they're
      // viewable offline even if the user never opened them online. Not awaited.
      if (page == 0) {
        unawaited(_prefetchMessages(models));
      }
      return Right(models.map((m) => m.toEntity()).toList());
    } on ServerException catch (e) {
      try {
        final cached = await _local.getCachedConversations(
          userId: userId,
          page: page,
          limit: limit,
        );
        return Right(cached.map((m) => m.toEntity()).toList());
      } on CacheException {
        return Left(ServerFailure(e.message));
      }
    }
  }

  /// Best-effort: fetch & cache the newest messages for conversations that have
  /// none cached yet, so they open instantly offline. Failures are ignored.
  Future<void> _prefetchMessages(List<ConversationModel> conversations) async {
    for (final c in conversations) {
      try {
        // Skip if we already have messages cached for this conversation.
        final existing = await _local.getCachedMessages(
          conversationId: c.id,
          page: 0,
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
      } on CacheException {
        // Nothing cached — fall through and fetch.
      }
      try {
        final messages = await _remote.getMessages(
          conversationId: c.id,
          page: 0,
          limit: AppConstants.messagePageSize,
        );
        if (messages.isNotEmpty) {
          await _local.cacheMessages(conversationId: c.id, messages: messages);
        }
      } catch (_) {
        // Best-effort prefetch; ignore failures.
      }
    }
  }

  @override
  Future<Either<Failure, List<ConversationEntity>>> getCachedConversations({
    required String userId,
    required int limit,
  }) async {
    try {
      final cached = await _local.getCachedConversations(
        userId: userId,
        page: 0,
        limit: limit,
      );
      return Right(cached.map((m) => m.toEntity()).toList());
    } on CacheException {
      return const Right([]); // empty cache is not an error
    }
  }

  @override
  Future<Either<Failure, MessageEntity>> saveMessage({
    required String conversationId,
    required MessageRole role,
    required String content,
    bool isPartial = false,
  }) async {
    try {
      final model = await _remote.saveMessage(
        conversationId: conversationId,
        role: role == MessageRole.user ? 'user' : 'assistant',
        content: content,
        isPartial: isPartial,
      );
      await _local.cacheMessages(
        conversationId: conversationId,
        messages: [model],
      );
      // Bump local recency so the offline rolling window stays "latest first".
      await _local.touchConversation(conversationId);
      return Right(model.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<MessageEntity>>> getMessages({
    required String conversationId,
    required int page,
    required int limit,
  }) async {
    // Offline: serve cache directly instead of waiting for a doomed call.
    if (!await _network.isConnected) {
      try {
        final cached = await _local.getCachedMessages(
          conversationId: conversationId,
          page: page,
          limit: limit,
        );
        return Right(cached.map((m) => m.toEntity()).toList());
      } on CacheException {
        return const Left(NetworkFailure());
      }
    }
    try {
      final models = await _remote.getMessages(
        conversationId: conversationId,
        page: page,
        limit: limit,
      );
      await _local.cacheMessages(
        conversationId: conversationId,
        messages: models,
      );
      return Right(models.map((m) => m.toEntity()).toList());
    } on ServerException catch (e) {
      try {
        final cached = await _local.getCachedMessages(
          conversationId: conversationId,
          page: page,
          limit: limit,
        );
        return Right(cached.map((m) => m.toEntity()).toList());
      } on CacheException {
        return Left(ServerFailure(e.message));
      }
    }
  }

  @override
  Future<Either<Failure, List<MessageEntity>>> getCachedMessages({
    required String conversationId,
    required int limit,
  }) async {
    try {
      final cached = await _local.getCachedMessages(
        conversationId: conversationId,
        page: 0,
        limit: limit,
      );
      return Right(cached.map((m) => m.toEntity()).toList());
    } on CacheException {
      return const Right([]); // empty cache is not an error
    }
  }

  @override
  Future<Either<Failure, MessageEntity>> updateMessage({
    required String messageId,
    required String content,
    required bool isPartial,
  }) async {
    // For now we re-insert as a new message — update can be added when Supabase
    // realtime subscriptions are introduced in a later phase
    return Left(const ServerFailure('updateMessage not implemented'));
  }

  @override
  Future<Either<Failure, Stream<String>>> streamCompletion({
    required List<Map<String, String>> messageHistory,
  }) async {
    try {
      final stream = _openAI.streamCompletion(messages: messageHistory);
      return Right(stream);
    } catch (e) {
      return Left(StreamFailure(e.toString()));
    }
  }

  @override
  Stream<Uint8List> synthesizeSpeechStream({required String text}) async* {
    // Guard consistently with every other repo method: don't attempt a doomed
    // network call offline — surface a clean, actionable error instead.
    if (!await _network.isConnected) {
      throw const ServerException('No internet connection. Connect and try again.');
    }
    yield* _tts.synthesize(text);
  }
}
