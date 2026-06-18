import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Provides the AES cipher used to encrypt the sensitive Hive boxes
/// (`userBox`, `conversationsBox`, `messagesBox`).
///
/// The 256-bit key never lives in the Hive files themselves — it is generated
/// once and persisted in the platform keystore (Android) / keychain (iOS) via
/// [FlutterSecureStorage], base64-encoded. On every later launch the same key
/// is read back so the encrypted boxes can be opened.
class HiveEncryptionHelper {
  HiveEncryptionHelper._();

  /// Secure-storage key under which the base64 Hive AES key is stored.
  static const String _keyName = 'hive_encryption_key';

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    // Use EncryptedSharedPreferences on Android so the key survives backups
    // safely and is hardware-backed where available.
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// Returns the [HiveAesCipher] for the encrypted boxes, generating and
  /// persisting a fresh key on first run and reusing it thereafter.
  static Future<HiveAesCipher> getCipher() async {
    final stored = await _secureStorage.read(key: _keyName);

    if (stored == null) {
      // First run on this device — mint a new key and persist it.
      final key = Hive.generateSecureKey();
      await _secureStorage.write(key: _keyName, value: base64UrlEncode(key));
      return HiveAesCipher(key);
    }

    final keyBytes = base64Url.decode(stored);
    return HiveAesCipher(keyBytes);
  }
}
