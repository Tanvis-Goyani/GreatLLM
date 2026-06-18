import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A frosted-glass container: translucent fill over a backdrop blur, with a
/// hairline border. The signature surface of the app.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final double blur;
  final Color? color;
  final VoidCallback? onTap;
  final Border? border;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.radius = 20,
    this.blur = 18,
    this.color,
    this.onTap,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final br = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Material(
          color: color ?? c.glass,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: br,
                border: border ?? Border.all(color: c.border, width: 1),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A slow, very subtle monochrome "aurora": soft blurred blobs drifting behind
/// content. Adds depth/motion without color. Place at the back of a Stack.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key});

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Monochrome blobs: a touch lighter/darker than the background.
    final blobA = c.isDark ? const Color(0xFF2A2A2A) : const Color(0xFFFFFFFF);
    final blobB = c.isDark ? const Color(0xFF1E1E1E) : const Color(0xFFE9E9E4);

    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value * 2 * math.pi;
            return Stack(
              children: [
                _blob(
                  blobA,
                  Alignment(0.7 + 0.15 * math.sin(t), -0.7 + 0.1 * math.cos(t)),
                  360,
                ),
                _blob(
                  blobB,
                  Alignment(-0.8 + 0.1 * math.cos(t), 0.6 + 0.15 * math.sin(t)),
                  420,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _blob(Color color, Alignment align, double size) {
    return Align(
      alignment: align,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}
