import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
    final iconData = WorshipIcons.getFaIcon(worship.iconName);
    final monthly = ref.watch(hijriMonthlyStatsProvider).value;
    final stat = monthly?.byWorship[worship.id];
    final isDaysGoal = WorshipGoal.isFastingDaysGoal(worship);
    final isCounter = worship.type == WorshipType.counter && !isDaysGoal;

    String? monthlyLabel;
    final hideStats = worship.category == 'quran' ||
        worship.seedKey == 'voluntary_fasting' ||
        worship.name.trim() == 'صيام التطوع';
    if (monthly != null && !hideStats) {
      // Only days on which this worship applies count (#22).
      final applicableDays = stat?.applicableDays ?? monthly.daysInMonth;
      final daysDone = stat?.completedDays ?? 0;
      if (isDaysGoal) {
        // Fasting days goal: fasted days vs. the month's goal (task 7).
        monthlyLabel =
            'شهر ${monthly.monthName}: $daysDone / ${WorshipGoal.monthlyDaysGoal(worship)} يوم';
      } else if (worship.type == WorshipType.boolean_) {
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
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
      backgroundColor: isDone ? AppColors.surface : AppColors.cardBg,
      border: Border.all(
        color: isDone
            ? AppColors.primaryLight.withValues(alpha: 0.6)
            : AppColors.beigeDark.withValues(alpha: 0.5),
        width: isDone ? 1.2 : 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FaIcon(iconData, color: catColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worship.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: isDone
                            ? AppColors.primaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    if (monthlyLabel != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        monthlyLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onOpenFeature != null)
                IconButton(
                  key: const ValueKey('worship-open'),
                  onPressed: onOpenFeature,
                  icon: const FaIcon(
                    FontAwesomeIcons.arrowUpRightFromSquare,
                    size: 16,
                  ),
                  color: AppColors.emerald,
                  tooltip: openFeatureTooltip ?? 'فتح',
                ),
              if (!isCounter) _buildActionWidget(context, homeActions),
              _buildMenu(context, ref),
            ],
          ),
          // Counters get their own row: progress + a roomy stepper, so the
          // name never gets squeezed at large text sizes.
          if (isCounter) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 52, end: 8),
              child: _buildCounter(homeActions),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMenu(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      key: const ValueKey('worship-menu'),
      icon: const FaIcon(
        FontAwesomeIcons.ellipsisVertical,
        size: 16,
        color: AppColors.textSecondary,
      ),
      tooltip: 'خيارات',
      padding: EdgeInsets.zero,
      // Keep a 44pt hit area while the icon stays small.
      constraints: const BoxConstraints(minWidth: 140, minHeight: 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              FaIcon(
                FontAwesomeIcons.pen,
                size: 14,
                color: AppColors.textSecondary,
              ),
              SizedBox(width: 12),
              Text('تعديل'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              FaIcon(
                FontAwesomeIcons.trashCan,
                size: 14,
                color: AppColors.error,
              ),
              SizedBox(width: 12),
              Text('حذف', style: TextStyle(color: AppColors.error)),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العبادة'),
        content: Text('هل تريد حذف "${worship.name}"؟ سيُحذف سجلها أيضاً.'),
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

  Widget _buildCounter(HomeActions homeActions) {
    final current = record?.currentValue ?? 0;
    final target = WorshipGoal.targetFor(worship);
    final bigStep = CounterStep.bigStepFor(target);
    final isGoalMet = current >= target;
    final canAdd = current < target;
    final progress = target <= 0 ? 0.0 : (current / target).clamp(0.0, 1.0);

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 200),
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: AppColors.beigeDark.withValues(alpha: 0.5),
                color: isGoalMet ? AppColors.primary : AppColors.primaryLight,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(
            color: isGoalMet
                ? AppColors.primary.withValues(alpha: 0.08)
                : AppColors.beigeLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isGoalMet ? AppColors.primary : AppColors.beigeDark,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HitTarget(
                key: const ValueKey('worship-decrement'),
                tooltip: 'إنقاص',
                onTap: current > 0
                    ? () => homeActions.incrementCounterWorship(
                        worship,
                        record,
                        delta: -1,
                      )
                    : null,
                child: FaIcon(
                  FontAwesomeIcons.minus,
                  size: 14,
                  color: current > 0
                      ? AppColors.textPrimary
                      : AppColors.textLight.withValues(alpha: 0.5),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48),
                child: Text(
                  '$current / $target',
                  key: const ValueKey('worship-counter-value'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isGoalMet
                        ? AppColors.primaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              _HitTarget(
                key: const ValueKey('worship-increment'),
                tooltip: bigStep != null
                    ? 'زيادة (اضغط مطولاً: +$bigStep)'
                    : 'زيادة',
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
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: canAdd
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.35),
                    shape: BoxShape.circle,
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.plus,
                    size: 13,
                    color: AppColors.textOnPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionWidget(BuildContext context, HomeActions homeActions) {
    if (worship.type == WorshipType.boolean_ ||
        WorshipGoal.isFastingDaysGoal(worship)) {
      // A fasting days goal is logged like a boolean: fasted today or not.
      final isChecked = WorshipGoal.isMet(worship, record);
      return SizedBox(
        width: 48,
        height: 48,
        child: Checkbox(
          key: const ValueKey('worship-toggle'),
          value: isChecked,
          activeColor: AppColors.primary,
          side: const BorderSide(color: AppColors.textLight, width: 1.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          onChanged: (_) => homeActions.toggleBooleanWorship(worship, record),
        ),
      );
    }

    // Quantity / duration: tap to type the value.
    final isQuranWird =
        worship.category == 'quran' || worship.seedKey == 'quran_wird';
    final current = record?.currentValue ?? 0;
    final target = WorshipGoal.targetFor(worship);
    final met = isQuranWird ? current > 0 : current >= target;
    return Tooltip(
      message: isQuranWird ? 'تسجيل عدد الأرباع' : 'تسجيل الكمية',
      child: InkWell(
        key: const ValueKey('worship-quantity'),
        onTap: () => _showQuantityDialog(context, homeActions, current),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: met
                ? AppColors.primary.withValues(alpha: 0.08)
                : AppColors.gold.withValues(alpha: 0.12),
            border: Border.all(color: met ? AppColors.primary : AppColors.gold),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FaIcon(
                FontAwesomeIcons.pen,
                size: 12,
                color: met ? AppColors.primaryDark : AppColors.goldDark,
              ),
              const SizedBox(width: 8),
              Text(
                isQuranWird ? '$current ربع' : '$current / $target',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: met ? AppColors.primaryDark : AppColors.goldDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
        onSave: (val) =>
            homeActions.updateQuantityWorship(worship, record, val),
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
    super.key,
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
        child: SizedBox(width: 44, height: 44, child: Center(child: child)),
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
    final isQuranWird = widget.worship.category == 'quran' ||
        widget.worship.seedKey == 'quran_wird';
    final target = WorshipGoal.targetFor(widget.worship);
    return AlertDialog(
      title: Text('تسجيل إنجاز: ${widget.worship.name}'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: _isQuantity ? 'عدد الأرباع' : 'عدد الدقائق',
          suffixText: _isQuantity ? 'ربع' : 'دقيقة',
          helperText: isQuranWird ? 'أدخل عدد الأرباع المقروءة' : 'الهدف اليومي: $target',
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
