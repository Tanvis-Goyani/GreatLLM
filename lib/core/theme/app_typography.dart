import 'package:flutter/material.dart';

/// Two-family type system, **bundled** as assets (no runtime download) so text
/// renders correctly even on a fresh offline launch:
/// - Space Grotesk (geometric) for headings / brand
/// - Inter (clean, legible) for body / UI
/// (JetBrains Mono is used for code blocks in the chat markdown.)
class AppTypography {
  AppTypography._();

  static const String _heading = 'SpaceGrotesk';
  static const String _body = 'Inter';

  // ─── Headings (Space Grotesk) ──────────────────────────────────────────────
  static TextStyle brand(Color c) => TextStyle(
    fontFamily: _heading,
    color: c,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static TextStyle displayLarge(Color c) => TextStyle(
    fontFamily: _heading,
    color: c,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.1,
  );

  static TextStyle heading(Color c) => TextStyle(
    fontFamily: _heading,
    color: c,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
  );

  static TextStyle title(Color c) => TextStyle(
    fontFamily: _heading,
    color: c,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  // ─── Body / UI (Inter) ─────────────────────────────────────────────────────
  static TextStyle body(Color c) =>
      TextStyle(fontFamily: _body, color: c, fontSize: 15, height: 1.45);

  static TextStyle bodyStrong(Color c) => TextStyle(
    fontFamily: _body,
    color: c,
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w600,
  );

  static TextStyle label(Color c) => TextStyle(
    fontFamily: _body,
    color: c,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );

  static TextStyle caption(Color c) =>
      TextStyle(fontFamily: _body, color: c, fontSize: 12, height: 1.3);

  static TextStyle overline(Color c) => TextStyle(
    fontFamily: _body,
    color: c,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
  );

  /// Builds a Material [TextTheme] so default widgets pick up the right fonts.
  static TextTheme textTheme(Color primary, Color secondary) {
    return TextTheme(
      displayLarge: displayLarge(primary),
      headlineMedium: heading(primary),
      titleLarge: title(primary),
      titleMedium: bodyStrong(primary),
      bodyLarge: body(primary),
      bodyMedium: body(primary),
      bodySmall: caption(secondary),
      labelLarge: label(primary),
      labelSmall: overline(secondary),
    );
  }
}
