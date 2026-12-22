import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/worship_icons.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';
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
    // Goal is evaluated against the worship's CURRENT target/type (#21).
    final isDone = WorshipGoal.isMet(worship, record);
    final catColor = WorshipIcons.getCategoryColor(worship.category);
    final iconData = WorshipIcons.getIcon(worship.iconName);
    final monthly = ref.watch(hijriMonthlyStatsProvider).value;
    final stat = monthly?.byWorship[worship.id];

    String? monthlyLabel;
    if (monthly != null) {
      // Only days on which this worship applies count (#22).
      final applicableDays = stat?.applicableDays ?? monthly.daysInMonth;
      if (worship.type == WorshipType.boolean_) {
        final daysDone = stat?.completedDays ?? 0;
        monthlyLabel =
            'شهر ${monthly.monthName}: $daysDone / $applicableDays يوم';
      } else {
        final dailyTarget = WorshipGoal.targetFor(worship);
        final monthTarget = dailyTarget * applicableDays;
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
            tooltip: 'خيارات',
            padding: EdgeInsets.zero,
            // Keep a 44pt hit area while the icon stays small.
            constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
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
        final target = WorshipGoal.targetFor(worship);
        final bigStep = CounterStep.bigStepFor(target);
        final isGoalMet = current >= target;
        final canAdd = current < target;

        // Visual pill stays compact; the +/- hit areas are 44x44 (UX).
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 9),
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
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HitTarget(
                  tooltip: 'إنقاص',
                  onTap: current > 0
                      ? () => homeActions.incrementCounterWorship(
                            worship,
                            record,
                            delta: -1,
                          )
                      : null,
                  child: Icon(
                    Icons.remove,
                    size: 16,
                    color: current > 0
                        ? AppColors.textPrimary
                        : AppColors.textLight.withValues(alpha: 0.4),
                  ),
                ),
                Text(
                  '$current / $target',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isGoalMet ? AppColors.primaryDark : AppColors.textPrimary,
                  ),
                ),
                _HitTarget(
                  tooltip: bigStep != null ? 'زيادة (اضغط مطولاً: +$bigStep)' : 'زيادة',
                  onTap: canAdd
                      ? () => homeActions.incrementCounterWorship(
                            worship,
                            record,
                            delta: 1,
                          )
                      : null,
                  onLongPress: canAdd && bigStep != null
                      ? () => homeActions.incrementCounterWorship(
                            worship,
                            record,
                            delta: bigStep,
                          )
                      : null,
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
          ],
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
    showDialog<void>(
      context: context,
      builder: (_) => _QuantityDialog(
        worship: worship,
        initialValue: initialValue,
        onSave: (val) => homeActions.updateQuantityWorship(worship, record, val),
      ),
    );
  }
}

/// 44x44 tap area around a small visual (iOS HIG / Material min target).
class _HitTarget extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String tooltip;

  const _HitTarget({
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        onLongPress: onLongPress,
        radius: 22,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Quantity / duration entry with validation (#14): accepts Arabic-Indic and
/// Persian digits, rejects empty/negative/too-large values with an inline
/// error instead of silently saving 0, and disposes its controller.
class _QuantityDialog extends StatefulWidget {
  final WorshipModel worship;
  final int initialValue;
  final Future<void> Function(int value) onSave;

  const _QuantityDialog({
    required this.worship,
    required this.initialValue,
    required this.onSave,
  });

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _saving = false;

  bool get _isQuantity => widget.worship.type == WorshipType.quantity;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = WorshipInputRules.validateQuantity(
      _controller.text,
      max: WorshipGoal.maxEntryFor(widget.worship),
    );
    if (!result.isValid) {
      setState(() => _error = result.error);
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    await widget.onSave(result.value!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final target = WorshipGoal.targetFor(widget.worship);
    return AlertDialog(
      title: Text('تسجيل إنجاز: ${widget.worship.name}'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: _isQuantity ? 'عدد الأرباع' : 'عدد الدقائق',
          suffixText: _isQuantity ? 'ربع' : 'دقيقة',
          helperText: 'الهدف اليومي: $target',
          errorText: _error,
        ),
        autofocus: true,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
