import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';

class HisnChapter {
  final String title;
  final List<String> texts;
  final List<String> footnotes;

  const HisnChapter({
    required this.title,
    required this.texts,
    required this.footnotes,
  });
}

class HisnChapterDetailScreen extends StatefulWidget {
  final HisnChapter chapter;

  const HisnChapterDetailScreen({super.key, required this.chapter});

  @override
  State<HisnChapterDetailScreen> createState() =>
      _HisnChapterDetailScreenState();
}

class _HisnChapterDetailScreenState extends State<HisnChapterDetailScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = widget.chapter.texts;
    final footnotes = widget.chapter.footnotes;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chapter.title),
      ),
      body: texts.isEmpty
          ? const Center(child: Text('لا توجد نصوص في هذا الباب'))
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: texts.length,
                    onPageChanged: (i) => setState(() => _currentIndex = i),
                    itemBuilder: (context, index) {
                      final text = texts[index];
                      final note =
                          index < footnotes.length ? footnotes[index] : null;
                      final isLong = text.length > 220;

                      return Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                        child: AppCard(
                          margin: EdgeInsets.zero,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${index + 1} من ${texts.length}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: Center(
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          text,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: isLong ? 16.5 : 19,
                                            fontWeight: FontWeight.bold,
                                            height: isLong ? 1.65 : 1.8,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        if (note != null &&
                                            note.trim().isNotEmpty) ...[
                                          const SizedBox(height: 14),
                                          const Divider(height: 1),
                                          const SizedBox(height: 8),
                                          Text(
                                            note,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.goldDark,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: const BoxDecoration(
                    color: AppColors.cardBg,
                    border:
                        Border(top: BorderSide(color: AppColors.beigeDark)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.swipe_rounded,
                          size: 16, color: AppColors.textLight),
                      const SizedBox(width: 8),
                      Text(
                        'اسحب يميناً أو يساراً للتنقل  •  ${_currentIndex + 1} / ${texts.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
