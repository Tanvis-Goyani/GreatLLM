import 'package:hive_ce/hive_ce.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import '../../../../core/constants/hive_constants.dart';
import '../../../../core/constants/supabase_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../chat/data/models/conversation_model.dart';
import '../../../chat/data/models/message_model.dart';
import '../models/user_model.dart';

// ─── Remote Data Source ──────────────────────────────────────────────────────

abstract class AuthRemoteDataSource {
  Future<UserModel> signIn({required String email, required String password});
  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
  });
  Future<void> signOut();

  /// True when Supabase still holds a (restored) auth session. Used to validate
  /// auto-login — a cached user with no live session means we're logged out.
  Future<bool> hasValidSession();
}

@LazySingleton(as: AuthRemoteDataSource)
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClient _supabase;

  AuthRemoteDataSourceImpl(this._supabase);

  @override
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthException('Sign in failed: no user returned');
      }

      return UserModel(
        id: user.id,
        email: user.email!,
        displayName:
            user.userMetadata?[UserMetadataKeys.displayName] as String?,
        createdAt: DateTime.parse(user.createdAt),
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  @override
  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {UserMetadataKeys.displayName: name},
      );

      final user = response.user;
      if (user == null) {
        throw const AuthException('Sign up failed: no user returned');
      }

      return UserModel(
        id: user.id,
        email: user.email!,
        displayName: name,
        createdAt: DateTime.parse(user.createdAt),
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  @override
  Future<bool> hasValidSession() async =>
      _supabase.auth.currentSession != null;
}

// ─── Local Data Source ───────────────────────────────────────────────────────

abstract class AuthLocalDataSource {
  Future<void> cacheUser(UserModel user);
  Future<UserModel?> getCachedUser();
  Future<void> clearUser();

  /// Wipe ALL local caches (user + conversations + messages) — used on logout
  /// so a different account on the same device never sees stale data.
  Future<void> clearAllCache();
}

@LazySingleton(as: AuthLocalDataSource)
class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final Box<UserModel> _userBox;

  AuthLocalDataSourceImpl(@Named(HiveConstants.userBox) this._userBox);

  static const _userKey = HiveConstants.cachedUserKey;

  @override
  Future<void> cacheUser(UserModel user) async {
    await _userBox.put(_userKey, user);
  }

  @override
  Future<UserModel?> getCachedUser() async {
    return _userBox.get(_userKey);
  }

  @override
  Future<void> clearUser() async {
    await _userBox.delete(_userKey);
  }

  @override
  Future<void> clearAllCache() async {
    await _userBox.clear();
    // Must use the SAME generic type the box was opened with — an untyped
    // Hive.box(name) throws "already open and of type Box<...>".
    await Hive.box<ConversationModel>(HiveConstants.conversationsBox).clear();
    await Hive.box<MessageModel>(HiveConstants.messagesBox).clear();
  }
}
