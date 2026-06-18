import 'package:hive_ce/hive_ce.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/hive_constants.dart';
import '../../../../core/constants/supabase_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

// ─── Remote ──────────────────────────────────────────────────────────────────

abstract class ChatRemoteDataSource {
  Future<ConversationModel> createConversation({
    required String userId,
    required String title,
  });

  Future<List<ConversationModel>> getConversations({
    required String userId,
    required int page,
    required int limit,
  });

  Future<MessageModel> saveMessage({
    required String conversationId,
    required String role,
    required String content,
    required bool isPartial,
  });

  Future<List<MessageModel>> getMessages({
    required String conversationId,
    required int page,
    required int limit,
  });
}

@LazySingleton(as: ChatRemoteDataSource)
class ChatRemoteDataSourceImpl implements ChatRemoteDataSource {
  final SupabaseClient _supabase;
  final Uuid _uuid;

  ChatRemoteDataSourceImpl(this._supabase, this._uuid);

  @override
  Future<ConversationModel> createConversation({
    required String userId,
    required String title,
  }) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final data = {
        ConversationColumns.id: _uuid.v4(),
        ConversationColumns.userId: userId,
        ConversationColumns.title: title,
        ConversationColumns.createdAt: now,
        ConversationColumns.updatedAt: now,
      };
      final response = await _supabase
          .from(SupabaseTables.conversations)
          .insert(data)
          .select()
          .single();
      return ConversationModel.fromJson(response);
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<List<ConversationModel>> getConversations({
    required String userId,
    required int page,
    required int limit,
  }) async {
    try {
      final offset = page * limit;
      // `messages!inner(id)` makes this an INNER join — only conversations that
      // have at least one message are returned, so empty chats are filtered out.
      // The nested `messages` field is ignored by ConversationModel.fromJson.
      final response = await _supabase
          .from(SupabaseTables.conversations)
          .select(
            '*, ${SupabaseTables.messages}!inner(${MessageColumns.id})',
          )
          .eq(ConversationColumns.userId, userId)
          .order(ConversationColumns.updatedAt, ascending: false)
          .range(offset, offset + limit - 1);
      return (response as List)
          .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<MessageModel> saveMessage({
    required String conversationId,
    required String role,
    required String content,
    required bool isPartial,
  }) async {
    try {
      final data = {
        MessageColumns.id: _uuid.v4(),
        MessageColumns.conversationId: conversationId,
        MessageColumns.role: role,
        MessageColumns.content: content,
        MessageColumns.isPartial: isPartial,
        MessageColumns.createdAt: DateTime.now().toUtc().toIso8601String(),
      };
      final response = await _supabase
          .from(SupabaseTables.messages)
          .insert(data)
          .select()
          .single();

      // Bump the parent conversation's updated_at so it sorts as most-recent.
      await _supabase
          .from(SupabaseTables.conversations)
          .update({
            ConversationColumns.updatedAt:
                DateTime.now().toUtc().toIso8601String(),
          })
          .eq(ConversationColumns.id, conversationId);

      return MessageModel.fromJson(response);
    } catch (e) {
      throw ServerException(e.toString());
    }
  }

  @override
  Future<List<MessageModel>> getMessages({
    required String conversationId,
    required int page,
    required int limit,
  }) async {
    try {
      final offset = page * limit;
      final response = await _supabase
          .from(SupabaseTables.messages)
          .select()
          .eq(MessageColumns.conversationId, conversationId)
          .order(MessageColumns.createdAt, ascending: false)
          .range(offset, offset + limit - 1);
      return (response as List)
          .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ServerException(e.toString());
    }
  }
}

// ─── Local (Hive) ─────────────────────────────────────────────────────────────

abstract class ChatLocalDataSource {
  Future<void> cacheConversations(List<ConversationModel> conversations);
  Future<List<ConversationModel>> getCachedConversations({
    required String userId,
    required int page,
    required int limit,
  });

  /// Bump a cached conversation's updatedAt to now, so the offline rolling
  /// window keeps the most-recently-active conversations (new in, old out).
  Future<void> touchConversation(String conversationId);

  Future<void> cacheMessages({
    required String conversationId,
    required List<MessageModel> messages,
  });
  Future<List<MessageModel>> getCachedMessages({
    required String conversationId,
    required int page,
    required int limit,
  });
}

@LazySingleton(as: ChatLocalDataSource)
class ChatLocalDataSourceImpl implements ChatLocalDataSource {
  final Box<ConversationModel> _conversationsBox;
  final Box<MessageModel> _messagesBox;

  ChatLocalDataSourceImpl(
    @Named(HiveConstants.conversationsBox) this._conversationsBox,
    @Named(HiveConstants.messagesBox) this._messagesBox,
  );

  @override
  Future<void> cacheConversations(List<ConversationModel> conversations) async {
    final map = {for (final c in conversations) c.id: c};
    await _conversationsBox.putAll(map);
    await _trimConversations();
  }

  @override
  Future<void> touchConversation(String conversationId) async {
    final existing = _conversationsBox.get(conversationId);
    if (existing == null) return;
    await _conversationsBox.put(
      conversationId,
      ConversationModel(
        id: existing.id,
        userId: existing.userId,
        title: existing.title,
        createdAt: existing.createdAt,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  /// Keep only the newest [AppConstants.conversationCacheSize] conversations
  /// (by updatedAt); evict the rest so Hive stays a bounded rolling window.
  Future<void> _trimConversations() async {
    if (_conversationsBox.length <= AppConstants.conversationCacheSize) return;
    final entries = _conversationsBox.toMap().entries.toList()
      ..sort((a, b) => b.value.updatedAt.compareTo(a.value.updatedAt));
    final staleKeys = entries
        .skip(AppConstants.conversationCacheSize)
        .map((e) => e.key)
        .toList();
    await _conversationsBox.deleteAll(staleKeys);
  }

  @override
  Future<List<ConversationModel>> getCachedConversations({
    required String userId,
    required int page,
    required int limit,
  }) async {
    final all = _conversationsBox.values
        .where((c) => c.userId == userId)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final offset = page * limit;
    if (offset >= all.length) throw const CacheException('No more cached conversations');
    return all.skip(offset).take(limit).toList();
  }

  @override
  Future<void> cacheMessages({
    required String conversationId,
    required List<MessageModel> messages,
  }) async {
    final map = {for (final m in messages) '${conversationId}_${m.id}': m};
    await _messagesBox.putAll(map);
    await _trimMessages(conversationId);
  }

  /// Keep only the newest [AppConstants.messageCacheSize] messages for a given
  /// conversation (by createdAt); evict older ones to bound the Hive window.
  Future<void> _trimMessages(String conversationId) async {
    final entries = _messagesBox
        .toMap()
        .entries
        .where((e) => e.value.conversationId == conversationId)
        .toList()
      ..sort((a, b) => b.value.createdAt.compareTo(a.value.createdAt));
    if (entries.length <= AppConstants.messageCacheSize) return;
    final staleKeys = entries
        .skip(AppConstants.messageCacheSize)
        .map((e) => e.key)
        .toList();
    await _messagesBox.deleteAll(staleKeys);
  }

  @override
  Future<List<MessageModel>> getCachedMessages({
    required String conversationId,
    required int page,
    required int limit,
  }) async {
    final all = _messagesBox.values
        .where((m) => m.conversationId == conversationId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final offset = page * limit;
    if (offset >= all.length) throw const CacheException('No more cached messages');
    return all.skip(offset).take(limit).toList();
  }
}