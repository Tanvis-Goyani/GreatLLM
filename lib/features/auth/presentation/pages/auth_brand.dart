import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// The GreatLLM wordmark + glyph, shared across auth screens.
class AuthBrand extends StatelessWidget {
  const AuthBrand({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.bolt_rounded, color: c.onAccent, size: 26),
        ),
        const SizedBox(width: 12),
        Text(AppStrings.appName, style: AppTypography.brand(c.textPrimary)),
      ],
    );
  }
}
