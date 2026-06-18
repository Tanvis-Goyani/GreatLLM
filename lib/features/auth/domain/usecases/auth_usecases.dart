import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

// ─── SignInUseCase ──────────────────────────────────────────────────────────

class SignInParams {
  final String email;
  final String password;
  const SignInParams({required this.email, required this.password});
}

@lazySingleton
class SignInUseCase extends UseCase<UserEntity, SignInParams> {
  final AuthRepository repository;
  SignInUseCase(this.repository);

  @override
  Future<Either<Failure, UserEntity>> call(SignInParams params) =>
      repository.signIn(email: params.email, password: params.password);
}

// ─── SignUpUseCase ──────────────────────────────────────────────────────────

class SignUpParams {
  final String name;
  final String email;
  final String password;
  const SignUpParams({
    required this.name,
    required this.email,
    required this.password,
  });
}

@lazySingleton
class SignUpUseCase extends UseCase<UserEntity, SignUpParams> {
  final AuthRepository repository;
  SignUpUseCase(this.repository);

  @override
  Future<Either<Failure, UserEntity>> call(SignUpParams params) =>
      repository.signUp(
        name: params.name,
        email: params.email,
        password: params.password,
      );
}

// ─── SignOutUseCase ─────────────────────────────────────────────────────────

@lazySingleton
class SignOutUseCase extends UseCase<Unit, NoParams> {
  final AuthRepository repository;
  SignOutUseCase(this.repository);

  @override
  Future<Either<Failure, Unit>> call(NoParams params) => repository.signOut();
}

// ─── GetCachedUserUseCase ───────────────────────────────────────────────────

@lazySingleton
class GetCachedUserUseCase extends UseCase<UserEntity?, NoParams> {
  final AuthRepository repository;
  GetCachedUserUseCase(this.repository);

  @override
  Future<Either<Failure, UserEntity?>> call(NoParams params) =>
      repository.getCachedUser();
}
