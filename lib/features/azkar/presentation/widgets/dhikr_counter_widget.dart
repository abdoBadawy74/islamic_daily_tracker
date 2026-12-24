import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';

/// Compact, display-only counter shown under a dhikr page. Counting happens
/// by tapping the page itself; this only shows progress and offers a reset.
class DhikrCounterWidget extends StatelessWidget {
  const DhikrCounterWidget({
    super.key,
    required this.count,
    required this.target,
    this.onReset,
    this.resetKey,
  });

  final int count;
  final int target;
  final VoidCallback? onReset;
  final Key? resetKey;

  @override
  Widget build(BuildContext context) {
    final done = count >= target;
    final pct = target > 0 ? (count / target).clamp(0.0, 1.0) : 0.0;
    final color = done ? AppColors.emerald : AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: done
            ? AppColors.emerald.withValues(alpha: 0.08)
            : AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: done
              ? AppColors.emerald.withValues(alpha: 0.4)
              : AppColors.beigeDark,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: pct),
                  duration: const Duration(milliseconds: 200),
                  builder: (_, v, _) => SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: v,
                      strokeWidth: 5,
                      backgroundColor: AppColors.beigeDark.withValues(
                        alpha: 0.5,
                      ),
                      color: color,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                ),
                done
                    ? const FaIcon(
                        FontAwesomeIcons.check,
                        size: 18,
                        color: AppColors.emerald,
                      )
                    : FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  done ? 'مكتمل، تقبّل الله منك' : '$count من $target',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: done ? AppColors.emerald : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  done
                      ? 'اضغط للانتقال إلى التالي'
                      : target > 1
                      ? 'اضغط على الصفحة للعدّ • المتبقي ${target - count}'
                      : 'اضغط على الصفحة عند الانتهاء',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onReset != null)
            IconButton(
              key: resetKey,
              onPressed: onReset,
              tooltip: 'إعادة تصفير العداد',
              icon: const FaIcon(
                FontAwesomeIcons.rotateLeft,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
