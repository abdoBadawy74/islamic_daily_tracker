import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';

class WorshipTypeBadge extends StatelessWidget {
  final WorshipType type;

  /// A fasting counter is tracked as a monthly goal of fasted days.
  final bool isFastingDaysGoal;

  const WorshipTypeBadge({
    super.key,
    required this.type,
    this.isFastingDaysGoal = false,
  });

  @override
  Widget build(BuildContext context) {
    final config = isFastingDaysGoal
        ? const _TypeConfig(
            label: 'أيام في الشهر',
            color: Color(0xFFE65100),
            icon: FontAwesomeIcons.calendarCheck,
          )
        : _getConfig(type);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: config.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: config.color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(config.icon, size: 11, color: config.color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              config.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: config.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _TypeConfig _getConfig(WorshipType type) {
    switch (type) {
      case WorshipType.boolean_:
        return const _TypeConfig(
          label: 'إنجاز/نعم-لا',
          color: AppColors.primary,
          icon: FontAwesomeIcons.squareCheck,
        );
      case WorshipType.counter:
        return const _TypeConfig(
          label: 'عداد',
          color: AppColors.goldDark,
          icon: FontAwesomeIcons.arrowTrendUp,
        );
      case WorshipType.quantity:
        return const _TypeConfig(
          label: 'كمية',
          color: AppColors.emerald,
          icon: FontAwesomeIcons.listUl,
        );
      case WorshipType.duration:
        return const _TypeConfig(
          label: 'مدة زمنية',
          color: Color(0xFF1E88E5),
          icon: FontAwesomeIcons.stopwatch,
        );
    }
  }
}

class _TypeConfig {
  final String label;
  final Color color;
  final FaIconData icon;

  const _TypeConfig({
    required this.label,
    required this.color,
    required this.icon,
  });
}
