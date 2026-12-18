import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/core/widgets/empty_state_widget.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/dhikr_counter_widget.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';

class AzkarDetailScreen extends ConsumerStatefulWidget {
  final AzkarCategory category;

  const AzkarDetailScreen({super.key, required this.category});

  @override
  ConsumerState<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends ConsumerState<AzkarDetailScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(azkarItemsByCategoryProvider(widget.category.id));
    final progressAsync = ref.watch(categoryProgressProvider(widget.category.id));
    final actions = ref.read(azkarActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt_rounded),
            tooltip: 'إعادة تصفير جميع أذكار هذا القسم',
            onPressed: () => _confirmResetCategory(actions),
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateWidget(
              title: 'لا توجد أذكار في هذا القسم',
            );
          }

          if (_currentIndex >= items.length) {
            _currentIndex = items.length - 1;
          }

          final progress = progressAsync.value ??
              const CategoryProgressSummary(
                totalItems: 0,
                completedItems: 0,
                percentage: 0,
              );

          return Column(
            children: [
              // Category Overall Progress Bar at Top
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: AppColors.surface,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إنجاز القسم: ${progress.completedItems} من ${items.length} ذكر',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${progress.percentage.toInt()}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearPercentIndicator(
                        lineHeight: 6.0,
                        percent: (progress.percentage / 100.0).clamp(0.0, 1.0),
                        padding: EdgeInsets.zero,
                        backgroundColor: AppColors.beigeDark.withValues(alpha: 0.5),
                        progressColor: AppColors.primary,
                        barRadius: const Radius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),

              // Swipeable PageView (Right / Left) with minimal scroll
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: items.length,
                  onPageChanged: (index) {
                    setState(() => _currentIndex = index);
                  },
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                      child: Column(
                        children: [
                          // Dhikr Card (fills available space, only internal text scrolls if very long)
                          Expanded(
                            child: AppCard(
                              margin: EdgeInsets.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              backgroundColor: AppColors.cardBg,
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          'الذكر ${index + 1} من ${items.length}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      if (item.isCompleted)
                                        const Row(
                                          children: [
                                            Icon(
                                              Icons.check_circle,
                                              color: AppColors.emerald,
                                              size: 16,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'تم',
                                              style: TextStyle(
                                                color: AppColors.emerald,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: Center(
                                      child: SingleChildScrollView(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildDhikrBody(item.text),
                                            if (item.source != null ||
                                                item.virtue != null) ...[
                                              const SizedBox(height: 10),
                                              const Divider(height: 1),
                                              const SizedBox(height: 8),
                                              if (item.source != null)
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons.menu_book,
                                                      size: 12,
                                                      color: AppColors.goldDark,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Flexible(
                                                      child: Text(
                                                        'المصدر: ${item.source!}',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color:
                                                              AppColors.goldDark,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              if (item.virtue != null) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  item.virtue!,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.textSecondary,
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Pinned Counter Widget (hidden/replaced for Awrad Ahl Sunnah — no finger tap icon)
                          if (widget.category.name.startsWith('وِرْدُ'))
                            _buildAwradActionBar(item, actions, index, items.length)
                          else
                            DhikrCounterWidget(
                              item: item,
                              onIncrement: () async {
                                final willComplete =
                                    item.currentCount + 1 >= item.repetitions;
                                await actions.incrementDhikr(
                                  item,
                                  widget.category.id,
                                );
                                if (willComplete &&
                                    index < items.length - 1 &&
                                    mounted) {
                                  await Future.delayed(
                                    const Duration(milliseconds: 220),
                                  );
                                  if (mounted && _pageController.hasClients) {
                                    _pageController.nextPage(
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeOutCubic,
                                    );
                                  }
                                }
                              },
                              onReset: () {
                                actions.resetDhikr(item, widget.category.id);
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Subtle Swipe Indicator Footer (replaces Next/Previous buttons)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  color: AppColors.cardBg,
                  border: Border(top: BorderSide(color: AppColors.beigeDark)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.swipe_rounded,
                      size: 16,
                      color: AppColors.textLight,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'اسحب يميناً أو يساراً للتنقل  •  ${_currentIndex + 1} / ${items.length}',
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
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }

  Widget _buildDhikrBody(String rawText) {
    final isLong = rawText.length > 220;
    final fontSize = isLong ? 16.5 : 19.0;
    final lineHeight = isLong ? 1.6 : 1.78;

    final parts = rawText
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (parts.length <= 1) {
      return Text(
        rawText,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          height: lineHeight,
          color: AppColors.textPrimary,
        ),
      );
    }

    return Column(
      children: parts.map((part) {
        final isIstiadha =
            part.contains('أَعُوذُ بِاللهِ مِنَ الشَّيْطَانِ الرَّجِيمِ');
        final isBasmala = part.contains('بِسْمِ اللهِ الرَّحْمَٰنِ الرَّحِيمِ');

        if (isIstiadha) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Text(
              part,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          );
        }

        if (isBasmala) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(
              part,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Text(
            part,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              height: lineHeight,
              color: AppColors.textPrimary,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAwradActionBar(
    AzkarItem item,
    AzkarActions actions,
    int index,
    int totalItems,
  ) {
    final isDone = item.isCompleted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDone
              ? AppColors.emerald.withValues(alpha: 0.45)
              : AppColors.beigeDark,
        ),
      ),
      child: Row(
        children: [
          if (isDone)
            const Row(
              children: [
                Icon(Icons.check_circle_rounded,
                    color: AppColors.emerald, size: 20),
                SizedBox(width: 6),
                Text(
                  'مكتمل',
                  style: TextStyle(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            )
          else
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(
                  item.repetitions > 1
                      ? Icons.add_circle_outline_rounded
                      : Icons.check_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                label: Text(
                  item.repetitions > 1
                      ? 'تسجيل قراءة (${item.currentCount} / ${item.repetitions})'
                      : 'تمت القراءة',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                onPressed: () async {
                  final willComplete =
                      item.currentCount + 1 >= item.repetitions;
                  await actions.incrementDhikr(item, widget.category.id);
                  if (willComplete && index < totalItems - 1 && mounted) {
                    await Future.delayed(const Duration(milliseconds: 220));
                    if (mounted && _pageController.hasClients) {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  }
                },
              ),
            ),
          if (isDone) const Spacer(),
          const SizedBox(width: 8),
          if (item.repetitions > 1 || isDone)
            IconButton(
              onPressed: () => actions.resetDhikr(item, widget.category.id),
              icon: const Icon(Icons.refresh_rounded, size: 20),
              tooltip: 'إعادة التصفير',
            ),
        ],
      ),
    );
  }

  void _confirmResetCategory(AzkarActions actions) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تصفير العدادات'),
        content: Text(
          'هل ترغب في إعادة تصفير جميع عدادات أذكار "${widget.category.name}"؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              actions.resetCategory(widget.category.id);
              Navigator.pop(ctx);
            },
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
  }
}
