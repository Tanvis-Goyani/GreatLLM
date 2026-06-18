import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

import 'app/bootstrap.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep the console clean: several plugins (Supabase, flutter_soloud) emit
  // through the `logging` package. Mute the root logger so none of them spam
  // the debug console. This only affects log output, not app behaviour.
  Logger.root.level = Level.OFF;
  // Bootstrap shows a branded splash on the first frame, then initialises
  // dotenv / Hive / Supabase / DI in the background and swaps in the app.
  runApp(const Bootstrap());
}
 