import 'package:hive_ce/hive_ce.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../domain/entities/user_entity.dart';
import '../../../../core/constants/hive_constants.dart';

part 'user_model.g.dart';

@HiveType(typeId: HiveConstants.userModelTypeId)
@JsonSerializable(fieldRename: FieldRename.snake)
class UserModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String email;

  @HiveField(2)
  final String? displayName;

  @HiveField(3)
  final DateTime createdAt;

  UserModel({
    required this.id,
    required this.email,
    this.displayName,
    required this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      _$UserModelFromJson(json);

  Map<String, dynamic> toJson() => _$UserModelToJson(this);

  factory UserModel.fromEntity(UserEntity entity) => UserModel(
    id: entity.id,
    email: entity.email,
    displayName: entity.displayName,
    createdAt: entity.createdAt,
  );

  UserEntity toEntity() => UserEntity(
    id: id,
    email: email,
    displayName: displayName,
    createdAt: createdAt,
  );
}
