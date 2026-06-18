class HiveConstants {
  HiveConstants._();
  static const String userBox = 'userBox';
  static const String conversationsBox = 'conversationsBox';
  static const String messagesBox = 'messagesBox';
  static const String preferencesBox = 'preferencesBox';

  // Keys within boxes
  static const String cachedUserKey = 'current_user'; // in userBox
  static const String themeModeKey = 'themeMode'; // in preferencesBox

  // Hive type IDs — NEVER change these after first build
  static const int userModelTypeId = 0;
  static const int conversationModelTypeId = 1;
  static const int messageModelTypeId = 2;
}
