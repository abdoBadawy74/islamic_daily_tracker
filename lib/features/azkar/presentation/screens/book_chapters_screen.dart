import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/hisn_chapter_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/pdf_book_viewer_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/azkar_tiles.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

final hisnChaptersProvider = FutureProvider<List<HisnChapter>>((ref) async {
  final raw = await rootBundle.loadString('assets/data/hisn_almuslim.json');
  final Map<String, dynamic> decoded = jsonDecode(raw) as Map<String, dynamic>;
  return decoded.entries.map((e) {
    final val = e.value as Map<String, dynamic>;
    final texts = (val['text'] as List<dynamic>? ?? [])
        .map((t) => t.toString().trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final footnotes = (val['footnote'] as List<dynamic>? ?? [])
        .map((f) => f.toString().trim())
        .toList();
    return HisnChapter(title: e.key, texts: texts, footnotes: footnotes);
  }).toList();
});

class BookChaptersScreen extends ConsumerStatefulWidget {
  final PdfBookInfo book;

  const BookChaptersScreen({super.key, required this.book});

  @override
  ConsumerState<BookChaptersScreen> createState() => _BookChaptersScreenState();
}

class _BookChaptersScreenState extends ConsumerState<BookChaptersScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final isAwrad = widget.book.key == 'awrad_ahl_sunnah';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title),
        actions: [
          IconButton(
            key: const ValueKey('book_open_pdf'),
            icon: const FaIcon(FontAwesomeIcons.solidFilePdf, size: 18),
            tooltip: 'عرض نسخة PDF',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PdfBookViewerScreen(book: widget.book),
                ),
              );
            },
          ),
        ],
      ),
      body: isAwrad ? _buildAwradBody() : _buildHisnOrNaseehaBody(),
    );
  }

  Widget _buildAwradBody() {
    final categoriesAsync = ref.watch(azkarCategoriesProvider);
    return categoriesAsync.when(
      data: (allCategories) {
        final chapters = allCategories
            .where((c) => c.name.startsWith('وِرْدُ'))
            .toList();
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: chapters.length,
          itemBuilder: (context, index) =>
              _ChapterCard(category: chapters[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('خطأ: $err')),
    );
  }

  Widget _buildHisnOrNaseehaBody() {
    final hisnAsync = ref.watch(hisnChaptersProvider);
    return hisnAsync.when(
      data: (allChapters) {
        var chapters = allChapters;
        if (widget.book.key == 'mokhtasar_naseeha') {
          chapters = allChapters
              .where(
                (c) =>
                    c.title.contains('فضل') ||
                    c.title.contains('الصباح') ||
                    c.title.contains('المساء') ||
                    c.title.contains('النوم') ||
                    c.title.contains('الاستيقاظ') ||
                    c.title.contains('الوضوء') ||
                    c.title.contains('الأذان') ||
                    c.title.contains('الصلاة') ||
                    c.title.contains('الركوع') ||
                    c.title.contains('السجود') ||
                    c.title.contains('الكرب') ||
                    c.title.contains('الهم') ||
                    c.title.contains('المريض') ||
                    c.title.contains('الاستغفار') ||
                    c.title.contains('البيت') ||
                    c.title.contains('المسجد') ||
                    c.title.contains('الطعام'),
              )
              .toList();
        }

        if (_search.isNotEmpty) {
          chapters = chapters.where((c) => c.title.contains(_search)).toList();
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                key: const ValueKey('book_chapters_search'),
                decoration: InputDecoration(
                  hintText: 'ابحث في أبواب ${widget.book.title}',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(14),
                    child: FaIcon(
                      FontAwesomeIcons.magnifyingGlass,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onChanged: (v) => setState(() => _search = v.trim()),
              ),
            ),
            if (chapters.isEmpty)
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'لا توجد أبواب مطابقة للبحث',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: chapters.length,
                  itemBuilder: (context, index) {
                    final ch = chapters[index];
                    return AppCard(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                HisnChapterDetailScreen(chapter: ch),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ch.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${ch.texts.length} ${ch.texts.length > 10 || ch.texts.length < 3 ? 'دعاء' : 'أدعية'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const ForwardChevron(),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('خطأ: $err')),
    );
  }
}

/// Font Awesome icon for an awrad category's stored icon name.
FaIconData awradIcon(String name) {
  switch (name) {
    case 'hands':
      return FontAwesomeIcons.handsPraying;
    case 'heart':
      return FontAwesomeIcons.solidHeart;
    case 'dhikr':
      return FontAwesomeIcons.fingerprint;
    case 'dua':
      return FontAwesomeIcons.handHoldingHeart;
    case 'secret':
      return FontAwesomeIcons.shieldHalved;
    case 'sun':
    case 'sunrise':
      return FontAwesomeIcons.solidSun;
    case 'moon':
      return FontAwesomeIcons.solidMoon;
    case 'sleep':
      return FontAwesomeIcons.bed;
    case 'prayer':
      return FontAwesomeIcons.personPraying;
    default:
      return FontAwesomeIcons.bookOpen;
  }
}

class _ChapterCard extends ConsumerWidget {
  final AzkarCategory category;

  const _ChapterCard({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(categoryProgressProvider(category.id));
    final iconData = awradIcon(category.iconName);

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(16),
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
              AzkarIconTile(icon: iconData),
              const SizedBox(width: 16),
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
              const SizedBox(width: 8),
              progressAsync.maybeWhen(
                data: (p) =>
                    p.totalItems > 0 && p.completedItems >= p.totalItems
                    ? const FaIcon(
                        FontAwesomeIcons.solidCircleCheck,
                        size: 18,
                        color: AppColors.emerald,
                      )
                    : const ForwardChevron(),
                orElse: () => const ForwardChevron(),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
