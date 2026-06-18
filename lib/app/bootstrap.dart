import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/hive_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/hive_encryption_helper.dart';
import '../features/auth/data/models/user_model.dart';
import '../features/chat/data/models/conversation_model.dart';
import '../features/chat/data/models/message_model.dart';
import '../injection/injection.dart';
import 'app.dart';
import 'splash_screen.dart';

/// Renders a branded splash on the FIRST frame, then runs all heavy init
/// (dotenv, Hive, Supabase, DI) in the background and swaps in [App]. This
/// removes the long black screen that came from awaiting init before runApp.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  bool _ready = false;
  Object? _error;

  // The one-time, non-idempotent globals: re-running these on a retry would
  // throw ("already initialized" / box already open / type already registered).
  // Flags let a retry skip a step that already succeeded and resume from the one
  // that failed, instead of restarting and crashing on the completed steps.
  bool _storageReady = false;
  bool _supabaseReady = false;
  bool _diReady = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _retry() {
    setState(() {
      _ready = false;
      _error = null;
    });
    _init();
  }

  Future<void> _init() async {
    try {
      await dotenv.load(fileName: '.env'); // idempotent: reloads the map

      await Hive.initFlutter(); // idempotent

      if (!_storageReady) {
        // Persist UI state in the app-support directory, not the temp directory —
        // iOS may purge temp at any time, silently dropping hydrated state.
        HydratedBloc.storage = await HydratedStorage.build(
          storageDirectory: HydratedStorageDirectory(
            (await getApplicationSupportDirectory()).path,
          ),
        );
        _storageReady = true;
      }
      _registerAdapters();

      // Encrypt the boxes that hold sensitive data (cached user + chat history)
      // with a single AES cipher whose key lives in the platform keystore.
      // The preferences box (theme only) stays in plain text.
      final cipher = await HiveEncryptionHelper.getCipher();
      await Future.wait([
        _openEncryptedBox<UserModel>(HiveConstants.userBox, cipher),
        _openEncryptedBox<ConversationModel>(
          HiveConstants.conversationsBox,
          cipher,
        ),
        _openEncryptedBox<MessageModel>(HiveConstants.messagesBox, cipher),
        Hive.openBox(HiveConstants.preferencesBox),
      ]);

      if (!_supabaseReady) {
        await Supabase.initialize(
          url: dotenv.env['SUPABASE_URL']!,
          anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
          // Silence Supabase's verbose init/auth/realtime console logging. It
          // defaults to kDebugMode, which floods the debug console; we never read
          // these lines, so turn them off without touching the init flow.
          debug: false,
        );
        _supabaseReady = true;
      }

      if (!_diReady) {
        await configureDependencies();
        _diReady = true;
      }
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _ready = true);
  }

  /// Opens an encrypted, typed box, migrating an existing **unencrypted** box
  /// from a prior install. Hive throws a [HiveError] when it tries to read a
  /// plain-text box with a cipher (and vice-versa); in that case we drop the
  /// old box file and recreate it encrypted. The cached slice is rebuilt from
  /// Supabase on next sync, so this one-time data loss on migration is
  /// acceptable.
  ///
  /// NOTE: this intentionally treats EVERY [HiveError] as "discard and rebuild",
  /// not just the cipher-mismatch migration — Hive has no distinct error type to
  /// tell them apart. So a genuinely corrupt box is also wiped here. That's a
  /// deliberate trade-off: these boxes are a disposable cache (Supabase is the
  /// source of truth), so recreating beats failing to launch.
  Future<Box<T>> _openEncryptedBox<T>(String name, HiveAesCipher cipher) async {
    try {
      return await Hive.openBox<T>(name, encryptionCipher: cipher);
    } on HiveError {
      await Hive.deleteBoxFromDisk(name);
      return Hive.openBox<T>(name, encryptionCipher: cipher);
    }
  }

  void _registerAdapters() {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(ConversationModelAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(MessageModelAdapter());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready && _error == null) return const App();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: SplashScreen(error: _ready ? _error : null, onRetry: _retry),
    );
  }
}
