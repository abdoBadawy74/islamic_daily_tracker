import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/theme/app_spacing.dart';

/// Friendly zero-state: a tinted icon badge, a title, optional subtitle and
/// an optional call to action.
class EmptyStateWidget extends StatelessWidget {
  /// Icon shown when [faIcon] is not provided. Accepts Material or
  /// `FontAwesomeIcons.x.data` icons.
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Preferred: a Font Awesome icon (overrides [icon]).
  final FaIconData? faIcon;

  /// Icon for the action button. Defaults to a plus.
  final FaIconData? actionIcon;

  /// Accent colour for the badge and icon. Defaults to the primary green.
  final Color? color;

  /// Tighter layout for use inside cards or short lists.
  final bool compact;

  const EmptyStateWidget({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.faIcon,
    this.actionIcon,
    this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? AppColors.primary;
    final badge = compact ? 64.0 : 88.0;
    final iconSize = compact ? 26.0 : 34.0;
    final usesFallback = faIcon == null && icon == Icons.inbox_outlined;

    final iconWidget = faIcon != null || usesFallback
        ? FaIcon(
            faIcon ?? FontAwesomeIcons.boxOpen,
            size: iconSize,
            color: accent,
          )
        : Icon(icon, size: iconSize + 6, color: accent);

    final body = Padding(
      padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xxl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: badge,
              height: badge,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: 0.14),
                    accent.withValues(alpha: 0.06),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: 0.12)),
              ),
              child: iconWidget,
            ),
            SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style:
                  (compact
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.titleLarge)
                      ?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.xl),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: FaIcon(actionIcon ?? FontAwesomeIcons.plus, size: 14),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );

    // Scroll only when the parent bounds our height (e.g. a short screen);
    // inside slivers / unbounded columns lay out at intrinsic height.
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: constraints.hasBoundedHeight
            ? SingleChildScrollView(child: body)
            : body,
      ),
    );
  }
}
