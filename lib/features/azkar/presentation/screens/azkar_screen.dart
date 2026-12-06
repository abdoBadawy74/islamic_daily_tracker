import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/worship_icons.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/pdf_book_viewer_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

class AzkarScreen extends ConsumerStatefulWidget {
  const AzkarScreen({super.key});

  @override
  ConsumerState<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends ConsumerState<AzkarScreen> {
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(azkarCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار'),
        actions: [
          IconButton(
            icon: const Icon(Icons.fingerprint_rounded),
            tooltip: 'المسبحة الإلكترونية',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ElectronicTasbihScreen()),
              );
            },
          ),
        ],
      ),
      body: categoriesAsync.when(
        data: (categories) {
          final selectedCategory = categories
              .where((c) => c.id == _selectedCategoryId)
              .firstOrNull;

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 14),
            children: [
              // 1. الكتب الثلاثة (PDF) فقط
              ...PdfBookInfo.defaultBooks.map(
                (book) => AppCard(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PdfBookViewerScreen(book: book),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf_rounded,
                          color: AppColors.goldDark,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              book.subtitle,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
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
                ),
              ),

              const SizedBox(height: 14),

              // 2. اختيار فئة الأذكار
              AppCard(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory?.id,
                      decoration: const InputDecoration(
                        labelText: 'اختيار فئة الأذكار',
                        prefixIcon: Icon(Icons.auto_stories_outlined,
                            color: AppColors.primary),
                      ),
                      hint: const Text('اختر فئة الأذكار لعرضها'),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setState(() => _selectedCategoryId = val);
                      },
                    ),
                    if (selectedCategory != null) ...[
                      const SizedBox(height: 12),
                      _SelectedCategoryCard(category: selectedCategory),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }
}

class _SelectedCategoryCard extends ConsumerWidget {
  final AzkarCategory category;

  const _SelectedCategoryCard({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(categoryProgressProvider(category.id));
    final iconData = WorshipIcons.getIcon(category.iconName);

    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14),
      backgroundColor: AppColors.beigeLight,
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
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(iconData, color: AppColors.primary, size: 24),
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
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      error: (_, _) => const SizedBox(),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: AppColors.primary,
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
