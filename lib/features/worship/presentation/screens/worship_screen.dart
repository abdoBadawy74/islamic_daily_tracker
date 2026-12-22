import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/worship_icons.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/worship_type_badge.dart';
import 'package:islamic_daily_tracker/features/worship/providers/worship_providers.dart';

class WorshipScreen extends ConsumerWidget {
  const WorshipScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filteredWorships = ref.watch(filteredWorshipsProvider);
    final allAsync = ref.watch(allWorshipsProvider);
    final selectedCat = ref.watch(selectedWorshipCategoryProvider);
    final controller = ref.read(worshipControllerProvider);

    final categories = [
      {'id': null, 'label': 'الكل'},
      {'id': 'prayer', 'label': 'الصلاة'},
      {'id': 'fasting', 'label': 'الصيام'},
      {'id': 'quran', 'label': 'القرآن'},
      {'id': 'azkar', 'label': 'الأذكار'},
      {'id': 'dua', 'label': 'الدعاء'},
      {'id': 'charity', 'label': 'الصدقة'},
      {'id': 'knowledge', 'label': 'العلم'},
      {'id': 'general', 'label': 'عادات'},
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('إدارة العبادات والعادات')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('worship-manage-add'),
        tooltip: 'إضافة عبادة جديدة',
        onPressed: () {
          showDialog(
            context: context,
            builder: (_) => const AddEditWorshipDialog(),
          );
        },
        backgroundColor: AppColors.primary,
        icon: const FaIcon(
          FontAwesomeIcons.plus,
          color: AppColors.textOnPrimary,
          size: 16,
        ),
        label: const Text(
          'إضافة عبادة',
          style: TextStyle(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // Category filter chips
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final isSelected = selectedCat == cat['id'];
                return ChoiceChip(
                  key: ValueKey('worship-filter-${cat['id'] ?? 'all'}'),
                  label: Text(cat['label'] as String),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.cardBg,
                  side: BorderSide(
                    color: isSelected ? AppColors.primary : AppColors.beigeDark,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? AppColors.textOnPrimary
                        : AppColors.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 13,
                  ),
                  onSelected: (_) {
                    ref.read(selectedWorshipCategoryProvider.notifier).state =
                        cat['id'];
                  },
                );
              },
            ),
          ),

          // Worship list
          Expanded(
            child: allAsync.when(
              data: (_) {
                if (filteredWorships.isEmpty) {
                  return const SingleChildScrollView(
                    child: CategoryEmptyState(
                      icon: FontAwesomeIcons.listCheck,
                      title: 'لا توجد عبادات في هذا التصنيف',
                      subtitle: 'يمكنك إضافة عبادة جديدة بالضغط على زر الإضافة بالأسفل',
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 4, bottom: 96),
                  itemCount: filteredWorships.length,
                  itemBuilder: (context, index) {
                    final worship = filteredWorships[index];
                    return _ManagedWorshipTile(
                      key: ValueKey('worship-manage-${worship.id}'),
                      worship: worship,
                      onToggleActive: () => controller.toggleActive(worship),
                      onEdit: () => showDialog(
                        context: context,
                        builder: (_) =>
                            AddEditWorshipDialog(worshipToEdit: worship),
                      ),
                      onDelete: () =>
                          _confirmDelete(context, controller, worship),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => const CategoryEmptyState(
                icon: FontAwesomeIcons.triangleExclamation,
                title: 'تعذر تحميل العبادات',
                subtitle: 'أغلق الصفحة وافتحها مرة أخرى',
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    WorshipController controller,
    WorshipModel worship,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العبادة'),
        content: Text(
          'هل أنت متأكد من رغبتك في حذف "${worship.name}" وجميع سجلاتها السابقة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              controller.deleteWorship(worship.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('تم حذف العبادة')));
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }
}

class _ManagedWorshipTile extends StatelessWidget {
  final WorshipModel worship;
  final VoidCallback onToggleActive;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ManagedWorshipTile({
    super.key,
    required this.worship,
    required this.onToggleActive,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final catColor = WorshipIcons.getCategoryColor(worship.category);
    final isDaysGoal = WorshipGoal.isFastingDaysGoal(worship);
    final active = worship.isActive;

    String? targetLabel;
    if (isDaysGoal) {
      targetLabel = 'الهدف: ${WorshipGoal.monthlyDaysGoal(worship)} يوم شهرياً';
    } else if (worship.target != null && worship.type != WorshipType.boolean_) {
      targetLabel = 'الهدف اليومي: ${worship.target}';
    }

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
      child: Row(
        children: [
          Opacity(
            opacity: active ? 1 : 0.45,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: FaIcon(
                WorshipIcons.getFaIcon(worship.iconName),
                color: catColor,
                size: 18,
              ),
            ),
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
                    fontWeight: FontWeight.bold,
                    color: active
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    WorshipTypeBadge(
                      type: worship.type,
                      isFastingDaysGoal: isDaysGoal,
                    ),
                    if (worship.isRamadanOnly)
                      _Tag(
                        label: 'رمضان',
                        color: AppColors.goldDark,
                        bg: AppColors.gold.withValues(alpha: 0.18),
                      ),
                    if (!active)
                      const _Tag(
                        label: 'متوقفة',
                        color: AppColors.textSecondary,
                        bg: AppColors.beigeDark,
                      ),
                    if (targetLabel != null)
                      Text(
                        targetLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Tooltip(
            message: active ? 'إيقاف العبادة' : 'تفعيل العبادة',
            child: Switch(
              key: const ValueKey('worship-active-switch'),
              value: active,
              activeThumbColor: AppColors.primary,
              onChanged: (_) => onToggleActive(),
            ),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('worship-manage-menu'),
            tooltip: 'خيارات',
            icon: const FaIcon(
              FontAwesomeIcons.ellipsisVertical,
              size: 16,
              color: AppColors.textSecondary,
            ),
            constraints: const BoxConstraints(minWidth: 140),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onSelected: (val) {
              if (val == 'edit') {
                onEdit();
              } else if (val == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (ctx) => const [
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
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  final Color bg;
  const _Tag({required this.label, required this.color, required this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
