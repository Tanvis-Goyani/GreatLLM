import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/chat_entities.dart';
import '../repositories/chat_repository.dart';

// ─── SendMessageUseCase ───────────────────────────────────────────────────────
// Saves user message + starts AI stream — returns the stream for BLoC to consume

class SendMessageParams {
  final String conversationId;
  final String userId;
  final String content;
  final List<Map<String, String>> messageHistory;

  const SendMessageParams({
    required this.conversationId,
    required this.userId,
    required this.content,
    required this.messageHistory,
  });
}

@lazySingleton
class SendMessageUseCase extends StreamUseCase<String, SendMessageParams> {
  final ChatRepository repository;
  SendMessageUseCase(this.repository);

  @override
  Future<Either<Failure, Stream<String>>> call(SendMessageParams params) async {
    // 1. Save user message to Supabase
    final saveResult = await repository.saveMessage(
      conversationId: params.conversationId,
      role: MessageRole.user,
      content: params.content,
    );
    if (saveResult.isLeft()) return Left(saveResult.fold((f) => f, (_) => const ServerFailure('')));

    // 2. Start AI stream
    return repository.streamCompletion(
      messageHistory: params.messageHistory,
    );
  }
}

// ─── SavePartialMessageUseCase ────────────────────────────────────────────────

class SavePartialMessageParams {
  final String conversationId;
  final String content;
  final bool isPartial;

  const SavePartialMessageParams({
    required this.conversationId,
    required this.content,
    this.isPartial = true,
  });
}

@lazySingleton
class SavePartialMessageUseCase extends UseCase<MessageEntity, SavePartialMessageParams> {
  final ChatRepository repository;
  SavePartialMessageUseCase(this.repository);

  @override
  Future<Either<Failure, MessageEntity>> call(SavePartialMessageParams params) =>
      repository.saveMessage(
        conversationId: params.conversationId,
        role: MessageRole.assistant,
        content: params.content,
        isPartial: params.isPartial,
      );
}

// ─── GetConversationsUseCase ──────────────────────────────────────────────────

class GetConversationsParams {
  final String userId;
  final int page;
  final int limit;

  const GetConversationsParams({
    required this.userId,
    required this.page,
    required this.limit,
  });
}

@lazySingleton
class GetConversationsUseCase extends UseCase<List<ConversationEntity>, GetConversationsParams> {
  final ChatRepository repository;
  GetConversationsUseCase(this.repository);

  @override
  Future<Either<Failure, List<ConversationEntity>>> call(GetConversationsParams params) =>
      repository.getConversations(
        userId: params.userId,
        page: params.page,
        limit: params.limit,
      );
}

// ─── GetMessagesUseCase ───────────────────────────────────────────────────────

class GetMessagesParams {
  final String conversationId;
  final int page;
  final int limit;

  const GetMessagesParams({
    required this.conversationId,
    required this.page,
    required this.limit,
  });
}

@lazySingleton
class GetMessagesUseCase extends UseCase<List<MessageEntity>, GetMessagesParams> {
  final ChatRepository repository;
  GetMessagesUseCase(this.repository);

  @override
  Future<Either<Failure, List<MessageEntity>>> call(GetMessagesParams params) =>
      repository.getMessages(
        conversationId: params.conversationId,
        page: params.page,
        limit: params.limit,
      );
}

// ─── CreateConversationUseCase ────────────────────────────────────────────────

class CreateConversationParams {
  final String userId;
  final String title;
  const CreateConversationParams({required this.userId, required this.title});
}

@lazySingleton
class CreateConversationUseCase extends UseCase<ConversationEntity, CreateConversationParams> {
  final ChatRepository repository;
  CreateConversationUseCase(this.repository);

  @override
  Future<Either<Failure, ConversationEntity>> call(CreateConversationParams params) =>
      repository.createConversation(userId: params.userId, title: params.title);
}

// ─── GetCachedConversationsUseCase ────────────────────────────────────────────
// Cache-only read (Hive) for instant first paint of the conversation list.

class GetCachedConversationsParams {
  final String userId;
  final int limit;
  const GetCachedConversationsParams({required this.userId, required this.limit});
}

@lazySingleton
class GetCachedConversationsUseCase
    extends UseCase<List<ConversationEntity>, GetCachedConversationsParams> {
  final ChatRepository repository;
  GetCachedConversationsUseCase(this.repository);

  @override
  Future<Either<Failure, List<ConversationEntity>>> call(
    GetCachedConversationsParams params,
  ) =>
      repository.getCachedConversations(userId: params.userId, limit: params.limit);
}

// ─── GetCachedMessagesUseCase ─────────────────────────────────────────────────
// Cache-only read (Hive) for instant first paint of a conversation's messages.

class GetCachedMessagesParams {
  final String conversationId;
  final int limit;
  const GetCachedMessagesParams({required this.conversationId, required this.limit});
}

@lazySingleton
class GetCachedMessagesUseCase
    extends UseCase<List<MessageEntity>, GetCachedMessagesParams> {
  final ChatRepository repository;
  GetCachedMessagesUseCase(this.repository);

  @override
  Future<Either<Failure, List<MessageEntity>>> call(
    GetCachedMessagesParams params,
  ) =>
      repository.getCachedMessages(
        conversationId: params.conversationId,
        limit: params.limit,
      );
}

// ─── SynthesizeSpeechUseCase ──────────────────────────────────────────────────
// Streams raw PCM chunks for an assistant message via Groq TTS.

class SynthesizeSpeechParams {
  final String text;
  const SynthesizeSpeechParams({required this.text});
}

@lazySingleton
class SynthesizeSpeechUseCase {
  final ChatRepository repository;
  SynthesizeSpeechUseCase(this.repository);

  Stream<Uint8List> call(SynthesizeSpeechParams params) =>
      repository.synthesizeSpeechStream(text: params.text);
}
