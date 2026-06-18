import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:injectable/injectable.dart';

import '../constants/hive_constants.dart';

/// Holds the app's [ThemeMode] (system / light / dark), persisted in Hive so the
/// user's choice survives restarts.
@injectable
class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit() : super(_load());

  static const _key = HiveConstants.themeModeKey;

  static ThemeMode _load() {
    final box = Hive.box(HiveConstants.preferencesBox);
    switch (box.get(_key, defaultValue: 'system') as String) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  void setMode(ThemeMode mode) {
    Hive.box(HiveConstants.preferencesBox).put(_key, mode.name);
    emit(mode);
  }

  /// Cycle system → light → dark → system for a one-tap toggle.
  void cycle() {
    final next = switch (state) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    setMode(next);
  }
}
