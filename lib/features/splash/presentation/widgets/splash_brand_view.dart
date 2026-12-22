import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';

/// Branded splash visuals.
///
/// Frame 0 matches the native launch screen exactly (same background colour,
/// same 120 px emblem at the screen centre). As [progress] runs 0 → 1 the
/// emblem rises, the night-mosque illustration fades in from the bottom and
/// the name, tagline and loader appear under the emblem.
class SplashBrandView extends StatelessWidget {
  const SplashBrandView({super.key, required this.progress});

  final Animation<double> progress;

  static const String emblemAsset = 'assets/branding/splash_emblem.png';
  static const String illustrationAsset =
      'assets/branding/splash_illustration.png';

  /// Same colour as the native launch screen (pubspec flutter_native_splash).
  static const Color background = AppColors.splashBackground;

  static const String tagline = 'رفيقك اليومي للصلوات والقرآن والأذكار';

  /// Size of the emblem; must match the native splash (120 dp / pt).
  static const double emblemSize = 120;

  // Illustration geometry (viewBox 360 × 400): the tallest silhouette (the
  // dome finial) starts ~37% from the top; everything above is sky.
  static const double _illustrationAspect = 400 / 360;
  static const double _skylineTop = 0.37;

  // Height of everything below the emblem centre: half emblem, gap, name,
  // gap, ornament, gap, tagline, gap, loader.
  static const double _blockBelowCentre =
      emblemSize / 2 + 20 + 50 + 6 + 10 + 8 + 22 + 28 + 4;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFF041D13),
      ),
      child: Material(
        color: AppColors.splashBackground,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final h = c.maxHeight;
            final pad = MediaQuery.paddingOf(context);

            // Illustration: full width on phones; capped on tablets / landscape.
            final illoWidth = w <= 600
                ? w
                : math.min(w, h * 0.55 / _illustrationAspect);
            final illoHeight = illoWidth * _illustrationAspect;
            final skylineY = h - illoHeight * (1 - _skylineTop);

            // Where the emblem settles: above the skyline, never under the
            // status bar, and at most at the centre.
            final restCentre = math.max(
              pad.top + emblemSize / 2 + 16,
              math.min(h / 2 - 64, skylineY - 12 - _blockBelowCentre),
            );
            final rise = math.max(0.0, h / 2 - restCentre);

            final move = CurvedAnimation(
              parent: progress,
              curve: const Interval(0.0, 0.75, curve: Curves.easeInOutCubic),
            );
            final illoFade = CurvedAnimation(
              parent: progress,
              curve: const Interval(0.15, 0.85, curve: Curves.easeOut),
            );
            final textFade = CurvedAnimation(
              parent: progress,
              curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                // Night mosque scene, anchored to the bottom.
                Positioned(
                  left: (w - illoWidth) / 2,
                  width: illoWidth,
                  bottom: 0,
                  height: illoHeight,
                  child: FadeTransition(
                    opacity: illoFade,
                    child: _EdgeFade(
                      fadeSides: illoWidth < w - 1,
                      child: Image.asset(
                        illustrationAsset,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: progress,
                  builder: (context, _) {
                    final centre = h / 2 - rise * move.value;
                    final slide = 12 * (1 - textFade.value);
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          left: (w - emblemSize) / 2,
                          top: centre - emblemSize / 2,
                          width: emblemSize,
                          height: emblemSize,
                          child: Image.asset(
                            emblemAsset,
                            filterQuality: FilterQuality.medium,
                            semanticLabel: AppConstants.appName,
                          ),
                        ),
                        Positioned(
                          left: 24,
                          right: 24,
                          top: centre + emblemSize / 2 + 20 + slide,
                          child: Opacity(
                            opacity: textFade.value,
                            child: const _TitleBlock(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppConstants.appName,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          maxLines: 1,
          style: const TextStyle(
            fontFamily: 'UthmanicHafs',
            fontSize: 34,
            height: 1.45,
            color: Color(0xFFFFF8E7),
            shadows: [
              Shadow(
                color: Color(0x66000000),
                blurRadius: 12,
                offset: Offset(0, 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const _Ornament(),
        const SizedBox(height: 8),
        Text(
          SplashBrandView.tagline,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.goldLight.withValues(alpha: 0.92),
            fontWeight: FontWeight.w500,
            fontSize: 14,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        const _GoldLoader(),
      ],
    );
  }
}

/// A thin gold rule with a small eight-point star, echoing the emblem.
class _Ornament extends StatelessWidget {
  const _Ornament();

  @override
  Widget build(BuildContext context) {
    Widget rule(bool leading) => Container(
      width: 44,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.gold.withValues(alpha: 0),
            AppColors.gold.withValues(alpha: 0.9),
          ],
          begin: leading ? Alignment.centerLeft : Alignment.centerRight,
          end: leading ? Alignment.centerRight : Alignment.centerLeft,
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        rule(true),
        const SizedBox(width: 8),
        const CustomPaint(size: Size(10, 10), painter: _StarPainter()),
        const SizedBox(width: 8),
        rule(false),
      ],
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    final path = Path();
    for (var k = 0; k < 16; k++) {
      final a = -math.pi / 2 + k * math.pi / 8;
      final rad = k.isEven ? r : inner;
      final p = c + Offset(math.cos(a), math.sin(a)) * rad;
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Slim indeterminate gold bar.
class _GoldLoader extends StatelessWidget {
  const _GoldLoader();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'جارٍ التحميل',
      child: SizedBox(
        width: 72,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            minHeight: 3,
            color: AppColors.gold,
            backgroundColor: AppColors.gold.withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }
}

/// Fades the left/right edges of a capped-width illustration into the
/// background (tablets / landscape).
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.child, required this.fadeSides});

  final Widget child;
  final bool fadeSides;

  @override
  Widget build(BuildContext context) {
    if (!fadeSides) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, 0.12, 0.88, 1],
      ).createShader(rect),
      child: child,
    );
  }
}
