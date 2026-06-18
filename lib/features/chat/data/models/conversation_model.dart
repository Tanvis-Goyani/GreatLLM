import 'package:hive_ce/hive_ce.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../../core/constants/hive_constants.dart';
import '../../domain/entities/chat_entities.dart';

part 'conversation_model.g.dart';

@HiveType(typeId: HiveConstants.conversationModelTypeId)
@JsonSerializable(fieldRename: FieldRename.snake)
class ConversationModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String userId;

  @HiveField(2)
  final String title;

  @HiveField(3)
  final DateTime createdAt;

  @HiveField(4)
  final DateTime updatedAt;

  ConversationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) =>
      _$ConversationModelFromJson(json);

  Map<String, dynamic> toJson() => _$ConversationModelToJson(this);

  factory ConversationModel.fromEntity(ConversationEntity e) =>
      ConversationModel(
        id: e.id,
        userId: e.userId,
        title: e.title,
        createdAt: e.createdAt,
        updatedAt: e.updatedAt,
      );

  ConversationEntity toEntity() => ConversationEntity(
    id: id,
    userId: userId,
    title: title,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
