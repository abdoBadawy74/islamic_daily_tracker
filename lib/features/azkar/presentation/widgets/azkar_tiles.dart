import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';

/// Rounded square holding a Font Awesome icon (list leading).
class AzkarIconTile extends StatelessWidget {
  const AzkarIconTile({
    super.key,
    required this.icon,
    this.color = AppColors.primary,
  });
  final FaIconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: FaIcon(icon, color: color, size: 20),
    );
  }
}

/// "Open" chevron that points the reading direction (left in RTL).
class ForwardChevron extends StatelessWidget {
  const ForwardChevron({super.key});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return FaIcon(
      rtl ? FontAwesomeIcons.chevronLeft : FontAwesomeIcons.chevronRight,
      size: 14,
      color: AppColors.textLight,
    );
  }
}
