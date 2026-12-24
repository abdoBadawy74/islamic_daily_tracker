import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/dhikr_counter_widget.dart';

/// Ignores a tap that arrives less than [window] after the previous accepted
/// tap (accidental double-fire), while still allowing genuinely fast counting.
class TapDebouncer {
  TapDebouncer({
    this.window = const Duration(milliseconds: 80),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration window;
  final DateTime Function() _now;
  DateTime? _last;

  /// True if this tap should be handled.
  bool accept() {
    final now = _now();
    final last = _last;
    if (last != null && now.difference(last) < window) return false;
    _last = now;
    return true;
  }
}

/// Page-by-page reader for adhkar/duas.
///
/// * A normal tap anywhere on a page counts one repetition (light haptic).
///   Scrolling, swiping and long texts never count: only taps do, because the
///   tap recogniser loses the gesture arena as soon as the finger moves.
/// * When a page reaches its target it is marked done and the reader moves to
///   the next page after a short beat.
/// * After the last page there is a completion page.
class DhikrPageReader extends StatefulWidget {
  const DhikrPageReader({
    super.key,
    required this.itemCount,
    required this.contentBuilder,
    required this.countOf,
    required this.targetOf,
    required this.onCount,
    required this.completionTitle,
    this.onReset,
    this.onResetAll,
    this.itemLabel = 'الذكر',
    this.advanceDelay = const Duration(milliseconds: 350),
    this.now,
  });

  final int itemCount;

  /// Body of page [index] (the dhikr text, source, virtue...).
  final IndexedWidgetBuilder contentBuilder;
  final int Function(int index) countOf;
  final int Function(int index) targetOf;

  /// Adds one repetition to [index]. Returns true only for the tap that
  /// completed the item.
  final Future<bool> Function(int index) onCount;
  final void Function(int index)? onReset;

  /// Resets every item (offered on the completion page).
  final VoidCallback? onResetAll;
  final String itemLabel;
  final String completionTitle;
  final Duration advanceDelay;

  /// Clock for the tap debouncer (tests inject a fake one).
  final DateTime Function()? now;

  @override
  State<DhikrPageReader> createState() => DhikrPageReaderState();
}

class DhikrPageReaderState extends State<DhikrPageReader> {
  static const _pageAnim = Duration(milliseconds: 250);

  final PageController _controller = PageController();
  late final TapDebouncer _debouncer = TapDebouncer(now: widget.now);
  int _current = 0;

  /// True between a completing tap and the end of the auto-advance, so extra
  /// fast taps don't spill over to the next dhikr.
  bool _advancing = false;

  int get currentPage => _current;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isDone(int i) => widget.countOf(i) >= widget.targetOf(i);

  int get _doneCount {
    var n = 0;
    for (var i = 0; i < widget.itemCount; i++) {
      if (_isDone(i)) n++;
    }
    return n;
  }

  Future<void> goTo(int page) async {
    if (!_controller.hasClients) return;
    final target = page.clamp(0, widget.itemCount);
    await _controller.animateToPage(
      target,
      duration: _pageAnim,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleTap(int index) async {
    if (_advancing || !_debouncer.accept()) return;
    if (_isDone(index)) {
      // Already done: a tap simply moves on.
      unawaited(goTo(index + 1));
      return;
    }
    HapticFeedback.lightImpact();
    final completedNow = await widget.onCount(index);
    if (!completedNow || !mounted) return;
    HapticFeedback.mediumImpact();
    _advancing = true;
    try {
      await Future<void>.delayed(widget.advanceDelay);
      if (!mounted || _current != index) return;
      await goTo(index + 1);
    } finally {
      _advancing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.itemCount;
    final onCompletionPage = _current >= total;
    return Column(
      children: [
        _ProgressHeader(
          done: _doneCount,
          total: total,
          label: widget.itemLabel,
        ),
        Expanded(
          child: PageView.builder(
            key: const ValueKey('dhikr_reader_pager'),
            controller: _controller,
            itemCount: total + 1,
            onPageChanged: (i) => setState(() => _current = i),
            itemBuilder: (context, index) {
              if (index == total) return _buildCompletionPage(context);
              return _buildPage(context, index);
            },
          ),
        ),
        _NavFooter(
          current: _current,
          total: total,
          onCompletionPage: onCompletionPage,
          onPrev: _current > 0 ? () => goTo(_current - 1) : null,
          onNext: _current < total ? () => goTo(_current + 1) : null,
        ),
      ],
    );
  }

  Widget _buildPage(BuildContext context, int index) {
    final done = _isDone(index);
    final count = widget.countOf(index);
    final target = widget.targetOf(index);
    return GestureDetector(
      key: ValueKey('dhikr_reader_page_$index'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _handleTap(index),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: done
                      ? [
                          BoxShadow(
                            color: AppColors.emerald.withValues(alpha: 0.12),
                            blurRadius: 12,
                          ),
                        ]
                      : const [],
                ),
                child: AppCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  border: Border.all(
                    color: done
                        ? AppColors.emerald.withValues(alpha: 0.55)
                        : AppColors.beigeDark.withValues(alpha: 0.6),
                    width: done ? 1.5 : 1,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _Pill(
                            text:
                                '${widget.itemLabel} ${index + 1} من ${widget.itemCount}',
                          ),
                          const Spacer(),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: done
                                ? const Row(
                                    key: ValueKey('done'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      FaIcon(
                                        FontAwesomeIcons.solidCircleCheck,
                                        size: 16,
                                        color: AppColors.emerald,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'تم',
                                        style: TextStyle(
                                          color: AppColors.emerald,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  )
                                : const SizedBox.shrink(key: ValueKey('todo')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: widget.contentBuilder(context, index),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            DhikrCounterWidget(
              key: ValueKey('dhikr_counter_$index'),
              count: count,
              target: target,
              onReset: widget.onReset == null || count == 0
                  ? null
                  : () => widget.onReset!(index),
              resetKey: ValueKey('dhikr_reset_$index'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletionPage(BuildContext context) {
    final total = widget.itemCount;
    final done = _doneCount;
    final allDone = done >= total;
    final firstPending = List.generate(
      total,
      (i) => i,
    ).where((i) => !_isDone(i)).firstOrNull;
    return Padding(
      key: const ValueKey('dhikr_reader_completion'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: SingleChildScrollView(
          child: AppCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (allDone ? AppColors.emerald : AppColors.gold)
                        .withValues(alpha: 0.14),
                  ),
                  child: FaIcon(
                    allDone
                        ? FontAwesomeIcons.solidCircleCheck
                        : FontAwesomeIcons.handsPraying,
                    size: 32,
                    color: allDone ? AppColors.emerald : AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  allDone ? 'تقبّل الله منك' : 'لم تكتمل بعد',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  allDone
                      ? 'أتممت ${widget.completionTitle}'
                      : 'أنجزت $done من $total، وبقي ${total - done}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                if (!allDone && firstPending != null)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const ValueKey('dhikr_reader_first_pending'),
                      onPressed: () => goTo(firstPending),
                      icon: const FaIcon(
                        FontAwesomeIcons.arrowRotateLeft,
                        size: 16,
                      ),
                      label: const Text('الذهاب إلى أول ما لم يكتمل'),
                    ),
                  ),
                if (allDone)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const ValueKey('dhikr_reader_back'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const FaIcon(FontAwesomeIcons.check, size: 16),
                      label: const Text('إنهاء'),
                    ),
                  ),
                if (widget.onResetAll != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const ValueKey('dhikr_reader_restart'),
                      onPressed: () {
                        widget.onResetAll!();
                        goTo(0);
                      },
                      icon: const FaIcon(FontAwesomeIcons.rotateLeft, size: 16),
                      label: const Text('البدء من جديد'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({
    required this.done,
    required this.total,
    required this.label,
  });

  final int done;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: AppColors.surface,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'المكتمل: $done من $total',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                '${(pct * 100).round()}%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: pct),
              duration: const Duration(milliseconds: 250),
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: AppColors.beigeDark.withValues(alpha: 0.5),
                color: done >= total ? AppColors.emerald : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Previous / next controls. In RTL the next page lies to the left, so
/// "next" uses a left-pointing chevron and "previous" a right-pointing one.
class _NavFooter extends StatelessWidget {
  const _NavFooter({
    required this.current,
    required this.total,
    required this.onCompletionPage,
    required this.onPrev,
    required this.onNext,
  });

  final int current;
  final int total;
  final bool onCompletionPage;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final nextIcon = isRtl
        ? FontAwesomeIcons.chevronLeft
        : FontAwesomeIcons.chevronRight;
    final prevIcon = isRtl
        ? FontAwesomeIcons.chevronRight
        : FontAwesomeIcons.chevronLeft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const BoxDecoration(
        color: AppColors.cardBg,
        border: Border(top: BorderSide(color: AppColors.beigeDark)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('dhikr_reader_prev'),
              tooltip: 'السابق',
              onPressed: onPrev,
              icon: FaIcon(prevIcon, size: 18),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    onCompletionPage ? 'الخاتمة' : '${current + 1} / $total',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Text(
                    'اضغط على الصفحة للعدّ • اسحب للتنقل',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppColors.textLight),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('dhikr_reader_next'),
              tooltip: 'التالي',
              onPressed: onNext,
              icon: FaIcon(nextIcon, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
