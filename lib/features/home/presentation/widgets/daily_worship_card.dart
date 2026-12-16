import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/worship_icons.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';
import 'package:islamic_daily_tracker/features/worship/providers/worship_providers.dart';

class DailyWorshipCard extends ConsumerWidget {
  final WorshipModel worship;
  final DailyRecord? record;
  final VoidCallback? onOpenFeature;
  final String? openFeatureTooltip;

  const DailyWorshipCard({
    super.key,
    required this.worship,
    required this.record,
    this.onOpenFeature,
    this.openFeatureTooltip,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeActions = ref.read(homeActionsProvider);
    final isDone = record?.isGoalMet ?? false;
    final catColor = WorshipIcons.getCategoryColor(worship.category);
    final iconData = WorshipIcons.getIcon(worship.iconName);
    final monthly = ref.watch(hijriMonthlyStatsProvider).value;
    final stat = monthly?.byWorship[worship.id];

    String? monthlyLabel;
    if (monthly != null) {
      if (worship.type == WorshipType.boolean_) {
        final daysDone = stat?.completedDays ?? 0;
        monthlyLabel =
            'شهر ${monthly.monthName}: $daysDone / ${monthly.daysInMonth} يوم';
      } else {
        final dailyTarget = worship.target ?? 1;
        final monthTarget = dailyTarget * monthly.daysInMonth;
        final sum = stat?.sumValue ?? 0;
        monthlyLabel = 'شهر ${monthly.monthName}: $sum / $monthTarget';
      }
    }

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      backgroundColor: isDone ? AppColors.surface : AppColors.cardBg,
      border: isDone
          ? Border.all(
              color: AppColors.primaryLight.withValues(alpha: 0.5),
              width: 1.2,
            )
          : null,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(iconData, color: catColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  worship.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDone ? AppColors.primaryDark : AppColors.textPrimary,
                  ),
                ),
                if (monthlyLabel != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    monthlyLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.emerald,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onOpenFeature != null) ...[
            IconButton(
              onPressed: onOpenFeature,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              color: AppColors.emerald,
              tooltip: openFeatureTooltip ?? 'فتح',
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 2),
          ],
          // Interactive Action based on Type
          _buildActionWidget(context, homeActions),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18, color: AppColors.textLight),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onSelected: (value) {
              if (value == 'edit') {
                showDialog(
                  context: context,
                  builder: (_) => AddEditWorshipDialog(worshipToEdit: worship),
                );
              } else if (value == 'delete') {
                _confirmDelete(context, ref);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('تعديل')),
              PopupMenuItem(
                value: 'delete',
                child: Text('حذف', style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العبادة'),
        content: Text('هل تريد حذف "${worship.name}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              ref.read(worshipControllerProvider).deleteWorship(worship.id);
              Navigator.pop(ctx);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Widget _buildActionWidget(BuildContext context, HomeActions homeActions) {
    switch (worship.type) {
      case WorshipType.boolean_:
        final isChecked = record?.isCompleted ?? false;
        return Transform.scale(
          scale: 1.1,
          child: Checkbox(
            value: isChecked,
            activeColor: AppColors.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            onChanged: (_) => homeActions.toggleBooleanWorship(worship, record),
          ),
        );

      case WorshipType.counter:
        final current = record?.currentValue ?? 0;
        final target = worship.target ?? 5;
        final step = target <= 12 ? 1 : 10;
        final isGoalMet = current >= target;

        return Container(
          decoration: BoxDecoration(
            color: isGoalMet
                ? AppColors.primary.withValues(alpha: 0.1)
                : AppColors.beigeDark.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isGoalMet ? AppColors.primary : AppColors.beigeDark,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: current > 0
                    ? () => homeActions.incrementCounterWorship(
                          worship,
                          record,
                          delta: -step,
                        )
                    : null,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Icon(
                    Icons.remove,
                    size: 16,
                    color: current > 0
                        ? AppColors.textPrimary
                        : AppColors.textLight.withValues(alpha: 0.4),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$current / $target',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isGoalMet ? AppColors.primaryDark : AppColors.textPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: current < target
                    ? () => homeActions.incrementCounterWorship(
                          worship,
                          record,
                          delta: step,
                        )
                    : null,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isGoalMet
                        ? AppColors.primary.withValues(alpha: 0.45)
                        : AppColors.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add,
                    size: 14,
                    color: AppColors.textOnPrimary,
                  ),
                ),
              ),
            ],
          ),
        );

      case WorshipType.quantity:
      case WorshipType.duration:
        final current = record?.currentValue ?? 0;
        return InkWell(
          onTap: () => _showQuantityDialog(context, homeActions, current),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.gold),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.edit, size: 12, color: AppColors.goldDark),
                const SizedBox(width: 4),
                Text(
                  '$current',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }

  void _showQuantityDialog(
    BuildContext context,
    HomeActions homeActions,
    int initialValue,
  ) {
    final controller = TextEditingController(text: initialValue.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تسجيل إنجاز: ${worship.name}'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText:
                worship.type == WorshipType.quantity ? 'عدد الأرباع' : 'عدد الدقائق',
            suffixText:
                worship.type == WorshipType.quantity ? 'ربع' : 'دقيقة',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = int.tryParse(controller.text) ?? 0;
              homeActions.updateQuantityWorship(worship, record, val);
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
