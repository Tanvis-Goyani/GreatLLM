import 'package:hive_ce/hive_ce.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../../core/constants/hive_constants.dart';
import '../../domain/entities/chat_entities.dart';

part 'message_model.g.dart';

@HiveType(typeId: HiveConstants.messageModelTypeId)
@JsonSerializable(fieldRename: FieldRename.snake)
class MessageModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String conversationId;

  @HiveField(2)
  final String role; // 'user' | 'assistant'

  @HiveField(3)
  final String content;

  @HiveField(4)
  final bool isPartial;

  @HiveField(5)
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    required this.isPartial,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) =>
      _$MessageModelFromJson(json);

  Map<String, dynamic> toJson() => _$MessageModelToJson(this);

  factory MessageModel.fromEntity(MessageEntity e) => MessageModel(
    id: e.id,
    conversationId: e.conversationId,
    role: e.role == MessageRole.user ? 'user' : 'assistant',
    content: e.content,
    isPartial: e.isPartial,
    createdAt: e.createdAt,
  );

  MessageEntity toEntity() => MessageEntity(
    id: id,
    conversationId: conversationId,
    role: role == 'user' ? MessageRole.user : MessageRole.assistant,
    content: content,
    isPartial: isPartial,
    createdAt: createdAt,
  );
}
