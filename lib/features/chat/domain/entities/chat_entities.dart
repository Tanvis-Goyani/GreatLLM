import 'package:equatable/equatable.dart';

// ─── MessageEntity ────────────────────────────────────────────────────────────

enum MessageRole { user, assistant }

class MessageEntity extends Equatable {
  final String id;
  final String conversationId;
  final MessageRole role;
  final String content;
  final bool isPartial; // true if AI generation was stopped mid-way
  final DateTime createdAt;

  const MessageEntity({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    this.isPartial = false,
    required this.createdAt,
  });

  MessageEntity copyWith({String? content, bool? isPartial}) => MessageEntity(
    id: id,
    conversationId: conversationId,
    role: role,
    content: content ?? this.content,
    isPartial: isPartial ?? this.isPartial,
    createdAt: createdAt,
  );

  @override
  List<Object?> get props => [
    id,
    conversationId,
    role,
    content,
    isPartial,
    createdAt,
  ];
}

// ─── ConversationEntity ───────────────────────────────────────────────────────

class ConversationEntity extends Equatable {
  final String id;
  final String userId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ConversationEntity({
    required this.id,
    required this.userId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  ConversationEntity copyWith({String? title}) => ConversationEntity(
    id: id,
    userId: userId,
    title: title ?? this.title,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );

  @override
  List<Object> get props => [id, userId, title, createdAt, updatedAt];
}
