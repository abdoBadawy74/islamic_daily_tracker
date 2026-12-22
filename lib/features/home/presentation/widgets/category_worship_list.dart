import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/daily_worship_card.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

/// AppBar action that opens the add-worship dialog for [category].
class AddWorshipAction extends StatelessWidget {
  final String category;
  const AddWorshipAction({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('category-add-worship'),
      icon: const FaIcon(FontAwesomeIcons.plus, size: 20),
      tooltip: 'إضافة عبادة',
      onPressed: () => showDialog(
        context: context,
        builder: (_) => AddEditWorshipDialog(initialCategory: category),
      ),
    );
  }
}

/// Shared list builder that renders filtered daily worship items for a category screen.
class CategoryWorshipList extends ConsumerWidget {
  final bool Function(WorshipModel worship) filter;
  final VoidCallback? Function(WorshipModel worship)? onOpenFeatureBuilder;
  final String? Function(WorshipModel worship)? openTooltipBuilder;
  final String emptyTitle;
  final String emptySubtitle;

  /// Category pre-selected by the empty state's "add" action (null hides it).
  final String? addCategory;

  /// Shows a "x of y done" line above the list.
  final bool showSummary;

  const CategoryWorshipList({
    super.key,
    required this.filter,
    this.onOpenFeatureBuilder,
    this.openTooltipBuilder,
    this.emptyTitle = 'لا توجد عبادات في هذا القسم',
    this.emptySubtitle = 'أضف عبادة لتبدأ متابعتها يومياً',
    this.addCategory,
    this.showSummary = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worshipsAsync = ref.watch(activeWorshipsProvider);
    final recordsAsync = ref.watch(dailyRecordsProvider);

    return worshipsAsync.when(
      skipLoadingOnReload: true,
      data: (allWorships) {
        final worships = allWorships.where(filter).toList();
        if (worships.isEmpty) {
          return CategoryEmptyState(
            title: emptyTitle,
            subtitle: emptySubtitle,
            addCategory: addCategory,
          );
        }

        final records = recordsAsync.value ?? const <DailyRecord>[];
        DailyRecord? recordOf(WorshipModel w) {
          for (final r in records) {
            if (r.worshipId == w.id) return r;
          }
          return null;
        }

        final done = worships.where((w) => WorshipGoal.isMet(w, recordOf(w)));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showSummary)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  'أنجزت ${done.length} من ${worships.length}',
                  key: const ValueKey('category-summary'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            for (final worship in worships)
              DailyWorshipCard(
                key: ValueKey('worship-card-${worship.id}'),
                worship: worship,
                record: recordOf(worship),
                onOpenFeature: onOpenFeatureBuilder?.call(worship),
                openFeatureTooltip: openTooltipBuilder?.call(worship),
              ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => const CategoryEmptyState(
        icon: FontAwesomeIcons.triangleExclamation,
        title: 'تعذر تحميل العبادات',
        subtitle: 'أغلق الصفحة وافتحها مرة أخرى',
      ),
    );
  }
}

/// Consistent empty / error state for the category screens.
class CategoryEmptyState extends StatelessWidget {
  final FaIconData icon;
  final String title;
  final String? subtitle;
  final String? addCategory;

  const CategoryEmptyState({
    super.key,
    this.icon = FontAwesomeIcons.seedling,
    required this.title,
    this.subtitle,
    this.addCategory,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: FaIcon(icon, size: 24, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
          if (addCategory != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('category-empty-add'),
              onPressed: () => showDialog(
                context: context,
                builder: (_) =>
                    AddEditWorshipDialog(initialCategory: addCategory),
              ),
              icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
              label: const Text('إضافة عبادة'),
            ),
          ],
        ],
      ),
    );
  }
}
