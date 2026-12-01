import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/widgets/empty_state_widget.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/daily_worship_card.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

/// Shared list builder that renders filtered daily worship items for a category screen.
class CategoryWorshipList extends ConsumerWidget {
  final bool Function(WorshipModel worship) filter;
  final VoidCallback? Function(WorshipModel worship)? onOpenFeatureBuilder;
  final String? Function(WorshipModel worship)? openTooltipBuilder;
  final String emptyTitle;

  const CategoryWorshipList({
    super.key,
    required this.filter,
    this.onOpenFeatureBuilder,
    this.openTooltipBuilder,
    this.emptyTitle = 'لا توجد عبادات في هذا القسم',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worshipsAsync = ref.watch(activeWorshipsProvider);
    final recordsAsync = ref.watch(dailyRecordsProvider);

    return worshipsAsync.when(
      data: (allWorships) {
        final worships = allWorships.where(filter).toList();
        if (worships.isEmpty) {
          return EmptyStateWidget(title: emptyTitle);
        }

        final records = recordsAsync.value ?? [];
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: worships.length,
          itemBuilder: (context, index) {
            final worship = worships[index];
            final record = records.cast<DailyRecord?>().firstWhere(
                  (r) => r?.worshipId == worship.id,
                  orElse: () => null,
                );

            return DailyWorshipCard(
              worship: worship,
              record: record,
              onOpenFeature: onOpenFeatureBuilder?.call(worship),
              openFeatureTooltip: openTooltipBuilder?.call(worship),
            );
          },
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, _) => Center(child: Text('خطأ: $err')),
    );
  }
}
