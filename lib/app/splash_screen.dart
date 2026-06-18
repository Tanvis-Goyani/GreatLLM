import 'package:flutter/material.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/widgets/motion.dart';

/// Shown immediately on launch (so the first frame is branded, not black) while
/// the app bootstraps. Optionally surfaces a fatal init error with a retry
/// action so a transient failure (network/storage hiccup) isn't a dead end.
class SplashScreen extends StatelessWidget {
  final Object? error;
  final VoidCallback? onRetry;
  const SplashScreen({super.key, this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Center(
        child: FadeSlideIn(
          offsetY: 8,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.bolt_rounded, color: c.onAccent, size: 38),
              ),
              const SizedBox(height: 20),
              Text(AppStrings.appName, style: AppTypography.heading(c.textPrimary)),
              const SizedBox(height: 28),
              if (error == null)
                // Static indicator on purpose: an animated spinner drives a
                // per-frame ticker, but the root isolate is busy running init
                // (Hive / keystore / Supabase / DI) so the ticker can't fire —
                // which inflates the "Skipped frames" count. A static label
                // avoids that churn while init blocks the UI thread.
                Text(
                  AppStrings.starting,
                  style: AppTypography.body(c.textTertiary),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppStrings.couldNotStart,
                        textAlign: TextAlign.center,
                        style: AppTypography.body(c.textSecondary),
                      ),
                      if (onRetry != null) ...[
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: onRetry,
                          child: Text(AppStrings.tryAgain),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
