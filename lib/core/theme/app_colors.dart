import 'package:flutter/material.dart';

/// Near-monochrome, adaptive palette. The "accent" is intentionally just a
/// high-contrast neutral (near-black in light, near-white in dark) so the UI
/// stays calm and minimalist. Read via `context.colors`.
class AppPalette {
  final Brightness brightness;

  final Color background; // app background
  final Color surface; // sheets, app bars
  final Color surfaceAlt; // cards, inputs
  final Color surfaceMuted; // code blocks, secondary fills
  final Color glass; // translucent glass fill (used with blur)
  final Color border; // hairline dividers/outlines

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  final Color accent; // buttons, active state (monochrome)
  final Color onAccent; // text/icon on accent
  final Color userBubble; // outgoing message bubble fill
  final Color error;

  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceMuted,
    required this.glass,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.onAccent,
    required this.userBubble,
    required this.error,
  });

  bool get isDark => brightness == Brightness.dark;

  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF7F7F5),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF0F0ED),
    surfaceMuted: Color(0xFFECECEA),
    glass: Color(0xCCFFFFFF),
    border: Color(0xFFE4E4E0),
    textPrimary: Color(0xFF1A1A19),
    textSecondary: Color(0xFF6B6B66),
    textTertiary: Color(0xFFA0A09A),
    accent: Color(0xFF1A1A19),
    onAccent: Color(0xFFFFFFFF),
    userBubble: Color(0xFFEAEAE6),
    error: Color(0xFFB3261E),
  );

  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0E0E0E),
    surface: Color(0xFF151515),
    surfaceAlt: Color(0xFF1D1D1D),
    surfaceMuted: Color(0xFF242424),
    glass: Color(0xB31A1A1A),
    border: Color(0xFF2A2A2A),
    textPrimary: Color(0xFFECECEC),
    textSecondary: Color(0xFF9B9B9B),
    textTertiary: Color(0xFF6A6A6A),
    accent: Color(0xFFF4F4F2),
    onAccent: Color(0xFF111111),
    userBubble: Color(0xFF262626),
    error: Color(0xFFE5675F),
  );

  static AppPalette of(Brightness b) =>
      b == Brightness.dark ? dark : light;
}

extension AppPaletteX on BuildContext {
  /// The active monochrome palette for the current brightness.
  AppPalette get colors => AppPalette.of(Theme.of(this).brightness);
}
