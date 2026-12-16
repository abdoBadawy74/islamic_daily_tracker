import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/worship_icons.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/pdf_book_viewer_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

class BookChaptersScreen extends ConsumerWidget {
  final PdfBookInfo book;

  const BookChaptersScreen({super.key, required this.book});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(azkarCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(book.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'عرض نسخة PDF',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PdfBookViewerScreen(book: book),
                ),
              );
            },
          ),
        ],
      ),
      body: categoriesAsync.when(
        data: (allCategories) {
          final chapters = _filterChaptersForBook(allCategories, book.key);

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: chapters.length,
            itemBuilder: (context, index) {
              final cat = chapters[index];
              return _ChapterCard(category: cat);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }

  List<AzkarCategory> _filterChaptersForBook(
    List<AzkarCategory> all,
    String bookKey,
  ) {
    if (bookKey == 'awrad_ahl_sunnah') {
      return all.where((c) => c.name.startsWith('وِرْدُ')).toList();
    }
    if (bookKey == 'hisn_almuslim') {
      return all.where((c) => !c.name.startsWith('وِرْدُ')).toList();
    }
    // mokhtasar_naseeha: curated chapters of authentic adhkar & supplications
    const naseehaNames = [
      'أذكار الصباح',
      'أذكار المساء',
      'أذكار بعد الصلاة',
      'وِرْدُ السؤالات وجوامع الدعاء',
      'وِرْدُ الاستغفار والتوبة',
      'وِرْدُ الكرب والهم والحزن',
      'وِرْدُ الشكر والحمد',
    ];
    final filtered =
        all.where((c) => naseehaNames.contains(c.name)).toList();
    return filtered.isNotEmpty ? filtered : all;
  }
}

class _ChapterCard extends ConsumerWidget {
  final AzkarCategory category;

  const _ChapterCard({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(categoryProgressProvider(category.id));
    final iconData = WorshipIcons.getIcon(category.iconName);

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(14),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AzkarDetailScreen(category: category),
          ),
        );
      },
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(iconData, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    progressAsync.when(
                      data: (p) => Text(
                        '${p.completedItems} من ${p.totalItems} ذكر مكتمل',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      loading: () => const Text(
                        'جاري التحميل...',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textLight,
                        ),
                      ),
                      error: (_, _) => const SizedBox(),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: AppColors.textLight,
              ),
            ],
          ),
          const SizedBox(height: 10),
          progressAsync.when(
            data: (p) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearPercentIndicator(
                lineHeight: 5,
                percent: (p.percentage / 100.0).clamp(0.0, 1.0),
                padding: EdgeInsets.zero,
                backgroundColor: AppColors.beigeDark.withValues(alpha: 0.4),
                progressColor: p.percentage >= 100
                    ? AppColors.emerald
                    : AppColors.primary,
                barRadius: const Radius.circular(4),
              ),
            ),
            loading: () => const SizedBox(height: 5),
            error: (_, _) => const SizedBox(height: 5),
          ),
        ],
      ),
    );
  }
}
