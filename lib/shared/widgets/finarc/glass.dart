import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';

/// Shared "glass" look: translucent, softly lit surfaces over an ambient
/// gradient backdrop. Everything is derived from the theme brightness so the
/// whole app stays consistent in light and dark mode.
class Glass {
  const Glass._();

  /// Frosted fill used by cards and tiles.
  static Gradient fill(Brightness brightness, {double strength = 1}) {
    final dark = brightness == Brightness.dark;
    final top = dark ? 0.10 * strength : 0.78;
    final bottom = dark ? 0.04 * strength : 0.52;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: top.clamp(0, 1).toDouble()),
        Colors.white.withValues(alpha: bottom.clamp(0, 1).toDouble()),
      ],
    );
  }

  /// Hairline highlight border around glass surfaces.
  static Color border(Brightness brightness) => brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.white.withValues(alpha: 0.6);

  static List<BoxShadow> shadow(Brightness brightness) =>
      brightness == Brightness.dark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x12101828),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ];

  /// Recessed fill for tiles/inputs nested inside a glass card.
  static Color inset(Brightness brightness) => brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.06)
      : const Color(0xFFE6EAF7).withValues(alpha: 0.6);

  /// Opaque-enough tint for blurred overlays (sheets, dialogs, nav bar).
  static Color overlayTint(Brightness brightness, {double alpha = 0.72}) =>
      brightness == Brightness.dark
      ? const Color(0xFF111729).withValues(alpha: alpha)
      : Colors.white.withValues(alpha: alpha);
}

class _GlassBackdropScope extends InheritedWidget {
  const _GlassBackdropScope({required super.child});

  static bool exists(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GlassBackdropScope>() != null;

  @override
  bool updateShouldNotify(_GlassBackdropScope oldWidget) => false;
}

/// Ambient gradient with soft colour orbs painted behind the app content.
/// Painted once per route; nested scaffolds reuse the outer backdrop.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_GlassBackdropScope.exists(context)) return child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _GlassBackdropScope(
      child: ColoredBox(
        color: dark ? AppColors.darkBg : AppColors.lightBg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: _OrbPainter(dark: dark)),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  const _OrbPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    void orb(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    final w = size.width;
    final h = size.height;
    // Very low-opacity tints: enough to lift the background off a flat fill,
    // not enough to read as a glowing "neon" gradient.
    orb(
      Offset(w * 0.1, h * 0.06),
      w * 0.85,
      AppColors.glassOrbIndigo.withValues(alpha: dark ? 0.10 : 0.07),
    );
    orb(
      Offset(w * 1.0, h * 0.40),
      w * 0.75,
      AppColors.glassOrbCyan.withValues(alpha: dark ? 0.07 : 0.06),
    );
    orb(
      Offset(w * 0.1, h * 0.95),
      w * 0.80,
      (dark ? AppColors.glassOrbViolet : AppColors.glassOrbRose).withValues(
        alpha: dark ? 0.09 : 0.10,
      ),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.dark != dark;
}

/// Blurred frosted panel for surfaces that sit over scrolling content
/// (bottom sheets, floating bars). Use sparingly: blur is costly in lists.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.xl)),
    this.blur = 20,
    this.tintAlpha = 0.72,
    this.padding,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final double tintAlpha;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Glass.overlayTint(brightness, alpha: tintAlpha),
            borderRadius: borderRadius,
            border: Border.all(color: Glass.border(brightness), width: 0.9),
          ),
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
