import 'dart:typed_data';

import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/chat_entities.dart';

abstract class ChatRepository {
  // ── Conversations ──────────────────────────────────────────────────────────
  Future<Either<Failure, ConversationEntity>> createConversation({
    required String userId,
    required String title,
  });

  Future<Either<Failure, List<ConversationEntity>>> getConversations({
    required String userId,
    required int page,
    required int limit,
  });

  /// Cache-only read for instant first paint (newest [limit] from Hive).
  /// Returns an empty list (not a failure) when nothing is cached.
  Future<Either<Failure, List<ConversationEntity>>> getCachedConversations({
    required String userId,
    required int limit,
  });

  // ── Messages ───────────────────────────────────────────────────────────────
  Future<Either<Failure, MessageEntity>> saveMessage({
    required String conversationId,
    required MessageRole role,
    required String content,
    bool isPartial = false,
  });

  Future<Either<Failure, List<MessageEntity>>> getMessages({
    required String conversationId,
    required int page,
    required int limit,
  });

  /// Cache-only read for instant first paint (newest [limit] from Hive).
  /// Returns an empty list (not a failure) when nothing is cached.
  Future<Either<Failure, List<MessageEntity>>> getCachedMessages({
    required String conversationId,
    required int limit,
  });

  /// Update an existing message's content (e.g. partial → final or partial save)
  Future<Either<Failure, MessageEntity>> updateMessage({
    required String messageId,
    required String content,
    required bool isPartial,
  });

  // ── AI Streaming ───────────────────────────────────────────────────────────
  Future<Either<Failure, Stream<String>>> streamCompletion({
    required List<Map<String, String>> messageHistory,
  });

  // ── Text-to-speech ─────────────────────────────────────────────────────────
  /// Stream WAV audio chunks for [text] via Groq TTS (header + PCM, format: wav).
  /// WAV = header {44 bytes} + PCM chunks { i skips first 44 bytes for every chunk and converts that pcm block into Uint8List using below methode }
  Stream<Uint8List> synthesizeSpeechStream({required String text});
}
