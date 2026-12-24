import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/empty_state_widget.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/dhikr_page_reader.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';

/// Page-by-page reader of one azkar category. Tapping a page counts one
/// repetition; progress is persisted (per day) by [azkarItemsByCategoryProvider].
class AzkarDetailScreen extends ConsumerWidget {
  final AzkarCategory category;

  /// Clock for the tap debouncer (tests only).
  final DateTime Function()? debugNow;

  const AzkarDetailScreen({super.key, required this.category, this.debugNow});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(azkarItemsByCategoryProvider(category.id));
    final actions = ref.read(azkarActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(category.name),
        actions: [
          IconButton(
            key: const ValueKey('azkar_reset_category'),
            icon: const FaIcon(FontAwesomeIcons.rotateLeft, size: 18),
            tooltip: 'إعادة تصفير جميع أذكار هذا القسم',
            onPressed: () => _confirmResetCategory(context, actions),
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateWidget(title: 'لا توجد أذكار في هذا القسم');
          }
          return DhikrPageReader(
            itemCount: items.length,
            now: debugNow,
            completionTitle: category.name,
            countOf: (i) => items[i].currentCount,
            targetOf: (i) => items[i].repetitions,
            onCount: (i) => actions.incrementDhikr(items[i], category.id),
            onReset: (i) => actions.resetDhikr(items[i], category.id),
            onResetAll: () => actions.resetCategory(category.id),
            contentBuilder: (context, i) => _DhikrBody(item: items[i]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }

  void _confirmResetCategory(BuildContext context, AzkarActions actions) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تصفير العدادات'),
        content: Text(
          'هل ترغب في إعادة تصفير جميع عدادات أذكار "${category.name}"؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              actions.resetCategory(category.id);
              Navigator.pop(ctx);
            },
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
  }
}

class _DhikrBody extends StatelessWidget {
  const _DhikrBody({required this.item});
  final AzkarItem item;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DhikrText(text: item.text),
        if (item.source != null || item.virtue != null) ...[
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          if (item.source != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FaIcon(
                  FontAwesomeIcons.bookOpen,
                  size: 12,
                  color: AppColors.goldDark,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'المصدر: ${item.source!}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ),
          if (item.virtue != null) ...[
            const SizedBox(height: 6),
            Text(
              item.virtue!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Dhikr text with highlighted isti'adha / basmala paragraphs.
class DhikrText extends StatelessWidget {
  const DhikrText({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final isLong = text.length > 220;
    final fontSize = isLong ? 17.0 : 20.0;
    final lineHeight = isLong ? 1.7 : 1.85;
    final bodyStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: lineHeight,
      color: AppColors.textPrimary,
    );

    final parts = text
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (parts.length <= 1) {
      return Text(text, textAlign: TextAlign.center, style: bodyStyle);
    }

    return Column(
      children: parts.map((part) {
        final isIstiadha = part.contains(
          'أَعُوذُ بِاللهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
        );
        final isBasmala = part.contains('بِسْمِ اللهِ الرَّحْمَٰنِ الرَّحِيمِ');

        if (isIstiadha || isBasmala) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: isIstiadha
                ? BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Text(
              part,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(part, textAlign: TextAlign.center, style: bodyStyle),
        );
      }).toList(),
    );
  }
}
