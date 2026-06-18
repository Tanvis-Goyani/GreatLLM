import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_data_sources.dart';

const _offlineMessage = AppStrings.offline;

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;
  final NetworkInfo networkInfo;

  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.networkInfo,
  });

  // A raw network error string shouldn't reach the UI as-is.
  bool _looksOffline(String message) =>
      message.contains('SocketException') ||
      message.contains('Failed host lookup') ||
      message.contains('AuthRetryableFetchException') ||
      message.contains('ClientException');

  @override
  Future<Either<Failure, UserEntity>> signIn({
    required String email,
    required String password,
  }) async {
    // No hard connectivity pre-check (connectivity_plus reports type, not real
    // reachability, and can misreport). Attempt the call; map a genuine network
    // failure to a clean offline message below.
    try {
      final user = await remoteDataSource.signIn(
        email: email,
        password: password,
      );
      await localDataSource.cacheUser(user); // Cache for auto-login
      return Right(user.toEntity());
    } on AuthException catch (e) {
      if (_looksOffline(e.message)) {
        return Left(const NetworkFailure(_offlineMessage));
      }
      return Left(AuthFailure(e.message));
    } catch (e) {
      if (_looksOffline(e.toString())) {
        return Left(const NetworkFailure(_offlineMessage));
      }
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final user = await remoteDataSource.signUp(
        name: name,
        email: email,
        password: password,
      );
      await localDataSource.cacheUser(user);
      return Right(user.toEntity());
    } on AuthException catch (e) {
      if (_looksOffline(e.message)) {
        return Left(const NetworkFailure(_offlineMessage));
      }
      return Left(AuthFailure(e.message));
    } catch (e) {
      if (_looksOffline(e.toString())) {
        return Left(const NetworkFailure(_offlineMessage));
      }
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Unit>> signOut() async {
    try {
      await remoteDataSource.signOut();
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    }
    // Clearing the local cache is best-effort — it must never block (or crash)
    // a sign-out that already succeeded remotely.
    try {
      await localDataSource.clearAllCache();
    } catch (_) {
      // ignored — user is signed out regardless
    }
    return const Right(unit);
  }

  @override
  Future<Either<Failure, UserEntity?>> getCachedUser() async {
    try {
      final user = await localDataSource.getCachedUser();
      if (user == null) return const Right(null);

      // Offline-first auto-login: trust the cached user. We only force a logout
      // when we are ONLINE and Supabase confirms there is no session — and we
      // never wipe the data cache here (that's reserved for an explicit logout),
      // so going offline never destroys the user's cached conversations.
      if (await networkInfo.isConnected) {
        final hasSession = await remoteDataSource.hasValidSession();
        if (!hasSession) return const Right(null);
      }
      return Right(user.toEntity());
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    }
  }
}
