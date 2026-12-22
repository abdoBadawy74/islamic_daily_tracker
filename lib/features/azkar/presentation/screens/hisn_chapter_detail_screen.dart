import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/empty_state_widget.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/utils/repetition_parser.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/dhikr_page_reader.dart';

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

/// Reader of one Hisn al-Muslim chapter. Tapping a page counts one
/// repetition (count read from the text, e.g. "(ثلاث مرات)", default 1) and
/// moves on when done. Progress lives for the reading session only.
class HisnChapterDetailScreen extends StatefulWidget {
  final HisnChapter chapter;

  /// Clock for the tap debouncer (tests only).
  final DateTime Function()? debugNow;

  const HisnChapterDetailScreen({
    super.key,
    required this.chapter,
    this.debugNow,
  });

  @override
  State<HisnChapterDetailScreen> createState() =>
      _HisnChapterDetailScreenState();
}

class _HisnChapterDetailScreenState extends State<HisnChapterDetailScreen> {
  late final List<int> _targets = widget.chapter.texts
      .map(RepetitionParser.parse)
      .toList();
  late final List<int> _counts = List.filled(widget.chapter.texts.length, 0);

  Future<bool> _count(int i) async {
    if (_counts[i] >= _targets[i]) return false;
    setState(() => _counts[i]++);
    return _counts[i] >= _targets[i];
  }

  @override
  Widget build(BuildContext context) {
    final texts = widget.chapter.texts;
    final footnotes = widget.chapter.footnotes;

    return Scaffold(
      appBar: AppBar(title: Text(widget.chapter.title)),
      body: texts.isEmpty
          ? const EmptyStateWidget(title: 'لا توجد نصوص في هذا الباب')
          : DhikrPageReader(
              itemCount: texts.length,
              itemLabel: 'الدعاء',
              now: widget.debugNow,
              completionTitle: widget.chapter.title,
              countOf: (i) => _counts[i],
              targetOf: (i) => _targets[i],
              onCount: _count,
              onReset: (i) => setState(() => _counts[i] = 0),
              onResetAll: () =>
                  setState(() => _counts.fillRange(0, _counts.length, 0)),
              contentBuilder: (context, i) {
                final note = i < footnotes.length ? footnotes[i].trim() : '';
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DhikrText(text: texts[i]),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: FaIcon(
                              FontAwesomeIcons.bookOpen,
                              size: 12,
                              color: AppColors.goldDark,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              note,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.goldDark,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }
}
