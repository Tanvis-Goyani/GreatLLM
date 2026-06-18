import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  /// Sign in with email and password
  Future<Either<Failure, UserEntity>> signIn({
    required String email,
    required String password,
  });

  /// Sign up with name, email and password
  Future<Either<Failure, UserEntity>> signUp({
    required String name,
    required String email,
    required String password,
  });

  /// Sign out current user
  Future<Either<Failure, Unit>> signOut();

  /// Get locally cached user (for auto-login)
  Future<Either<Failure, UserEntity?>> getCachedUser();
}
