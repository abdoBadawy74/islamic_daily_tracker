import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/theme/app_spacing.dart';

/// Shared card surface: white, 16 px radius, hairline border and a soft
/// shadow. Tappable when [onTap] or [onLongPress] is set.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Border? border;
  final VoidCallback? onTap;
  final double borderRadius;

  /// Optional long-press handler.
  final VoidCallback? onLongPress;

  /// Optional background gradient (takes precedence over [backgroundColor]).
  final Gradient? gradient;

  /// Whether to draw the soft drop shadow. Defaults to true.
  final bool elevated;

  /// Optional accessibility label for tappable cards.
  final String? semanticLabel;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.border,
    this.onTap,
    this.borderRadius = AppRadius.card,
    this.onLongPress,
    this.gradient,
    this.elevated = true,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final interactive = onTap != null || onLongPress != null;

    Widget content = Padding(
      padding: padding ?? AppSpacing.cardPadding,
      child: child,
    );
    if (interactive) {
      content = InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: radius,
        splashColor: AppColors.primary.withValues(alpha: 0.08),
        highlightColor: AppColors.primary.withValues(alpha: 0.04),
        child: content,
      );
    }

    Widget card = Container(
      margin: margin ?? AppSpacing.cardMargin,
      decoration: BoxDecoration(
        color: gradient == null ? (backgroundColor ?? AppColors.cardBg) : null,
        gradient: gradient,
        borderRadius: radius,
        border:
            border ??
            Border.all(color: AppColors.outline.withValues(alpha: 0.7)),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: AppColors.deepGreen.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );

    if (interactive && semanticLabel != null) {
      card = Semantics(button: true, label: semanticLabel, child: card);
    }
    return card;
  }
}
