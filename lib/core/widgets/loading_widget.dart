import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/theme/app_spacing.dart';

/// Centered loading state: a slim spinner on a soft tinted disc with an
/// optional message underneath.
class LoadingWidget extends StatelessWidget {
  final String? message;

  /// Diameter of the spinner.
  final double size;

  /// Spinner colour. Defaults to the primary green.
  final Color? color;

  /// Hides the tinted disc (use inline, e.g. inside buttons or list rows).
  final bool compact;

  const LoadingWidget({
    super.key,
    this.message,
    this.size = 28,
    this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.primary;
    final spinner = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        color: accent,
        strokeWidth: size >= 24 ? 3 : 2,
        strokeCap: StrokeCap.round,
        backgroundColor: accent.withValues(alpha: 0.12),
      ),
    );

    return Center(
      child: Semantics(
        liveRegion: true,
        label: message ?? 'جارٍ التحميل',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (compact)
              spinner
            else
              Container(
                width: size * 2.3,
                height: size * 2.3,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
                child: spinner,
              ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
