import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';

class DualCalendarDialog extends StatefulWidget {
  final DateTime initialDate;

  /// User Hijri adjustment (AppSettings.hijriAdjustment).
  final int hijriOffset;

  const DualCalendarDialog({
    super.key,
    required this.initialDate,
    this.hijriOffset = 0,
  });

  @override
  State<DualCalendarDialog> createState() => _DualCalendarDialogState();
}

class _DualCalendarDialogState extends State<DualCalendarDialog> {
  late DateTime _displayedMonth;
  late DateTime _selectedDate;

  static const List<String> _gregorianMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> _weekHeaders = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = AppDateUtils.getDateOnly(widget.initialDate);
    _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = _displayedMonth;
    final daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final lastDay = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      daysInMonth,
    );

    // Saturday = 0, Sunday = 1, ..., Friday = 6
    final leadingEmpty = (firstDay.weekday + 1) % 7;

    final offset = widget.hijriOffset;
    final startHijri = AppDateUtils.hijriOf(firstDay, offsetDays: offset);
    final endHijri = AppDateUtils.hijriOf(lastDay, offsetDays: offset);
    final startHMonth = AppDateUtils.hijriMonthName(startHijri);
    final endHMonth = AppDateUtils.hijriMonthName(endHijri);
    final today = AppDateUtils.getDateOnly(DateTime.now());
    // No navigating past the current month: future days can't be logged (#12).
    final canGoNextMonth =
        _displayedMonth.year < today.year ||
        (_displayedMonth.year == today.year &&
            _displayedMonth.month < today.month);
    final hijriHeader = startHijri.hMonth == endHijri.hMonth
        ? '$startHMonth ${startHijri.hYear} هـ'
        : '$startHMonth - $endHMonth ${endHijri.hYear} هـ';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with Month Navigation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // RTL: previous month on the right, pointing outward (→).
                IconButton(
                  key: const ValueKey('calendar-prev-month'),
                  icon: const FaIcon(
                    FontAwesomeIcons.chevronRight,
                    color: AppColors.primary,
                    size: 16,
                  ),
                  tooltip: 'الشهر السابق',
                  onPressed: () {
                    setState(() {
                      _displayedMonth = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month - 1,
                        1,
                      );
                    });
                  },
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${_gregorianMonths[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hijriHeader,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
                // Next month on the left, pointing left (←).
                IconButton(
                  key: const ValueKey('calendar-next-month'),
                  icon: const FaIcon(FontAwesomeIcons.chevronLeft, size: 16),
                  color: AppColors.primary,
                  tooltip: 'الشهر التالي',
                  onPressed: canGoNextMonth
                      ? () {
                          setState(() {
                            _displayedMonth = DateTime(
                              _displayedMonth.year,
                              _displayedMonth.month + 1,
                              1,
                            );
                          });
                        }
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Weekday Headers
            Row(
              children: _weekHeaders
                  .map(
                    (w) => Expanded(
                      child: Center(
                        child: Text(
                          w,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),

            // Calendar Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: leadingEmpty + daysInMonth,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 4,
                childAspectRatio: 0.88,
              ),
              itemBuilder: (context, index) {
                if (index < leadingEmpty) {
                  return const SizedBox.shrink();
                }

                final day = index - leadingEmpty + 1;
                final date = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  day,
                );
                final hijri = AppDateUtils.hijriOf(date, offsetDays: offset);
                final isFuture = AppDateUtils.isFuture(date, now: today);
                final isSelected = AppDateUtils.isSameDay(date, _selectedDate);
                final isToday = AppDateUtils.isToday(date);
                final isWhiteDay =
                    hijri.hMonth != 9 &&
                    (hijri.hDay == 13 || hijri.hDay == 14 || hijri.hDay == 15);
                final isMonThu =
                    date.weekday == DateTime.monday ||
                    date.weekday == DateTime.thursday;

                return Opacity(
                  opacity: isFuture ? 0.35 : 1,
                  child: InkWell(
                    onTap: isFuture
                        ? null
                        : () => Navigator.of(context).pop(date),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : isToday
                            ? AppColors.gold.withValues(alpha: 0.16)
                            : AppColors.beigeLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryDark
                              : isToday
                              ? AppColors.gold
                              : Colors.transparent,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${hijri.hDay}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? AppColors.goldLight
                                  : isWhiteDay
                                  ? const Color(0xFFE65100)
                                  : AppColors.emerald,
                            ),
                          ),
                          if (isWhiteDay || isMonThu)
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.only(top: 1),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : isWhiteDay
                                    ? const Color(0xFFE65100)
                                    : AppColors.primaryLight,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Footer: Legend + Today shortcut
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      Text(
                        'أعلى: ميلادي',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textLight,
                        ),
                      ),
                      Text(
                        'أسفل: هجري',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('calendar-today'),
                  onPressed: () {
                    Navigator.of(context)
                        .pop(AppDateUtils.getDateOnly(DateTime.now()));
                  },
                  icon: const FaIcon(FontAwesomeIcons.calendarDay, size: 14),
                  label: const Text('اليوم'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
