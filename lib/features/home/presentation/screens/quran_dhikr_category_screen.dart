import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';

class QuranDhikrCategoryScreen extends ConsumerWidget {
  const QuranDhikrCategoryScreen({super.key});

  static const _linkedAzkarNames = {
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار النوم',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(azkarCategoriesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن والذكر والدعاء'),
        actions: [const AddWorshipAction(category: 'azkar')],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ورد القرآن - أذكار الصباح - أذكار المساء - أذكار النوم - الدعاء
            CategoryWorshipList(
              addCategory: 'azkar',
              filter: (w) =>
                  w.category == 'quran' ||
                  w.category == 'azkar' ||
                  w.category == 'dua' ||
                  w.category == 'dhikr',
              openTooltipBuilder: (w) =>
                  _linkedAzkarNames.contains(w.name.trim())
                  ? 'فتح ${w.name}'
                  : null,
              onOpenFeatureBuilder: (w) {
                final name = w.name.trim();
                if (!_linkedAzkarNames.contains(name)) return null;
                final matches = categories
                    .where((c) => c.name.trim() == name)
                    .toList();
                if (matches.isEmpty) return null;
                return () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AzkarDetailScreen(category: matches.first),
                    ),
                  );
                };
              },
            ),

            const SizedBox(height: 12),

            // عداد الذكر المطلق (Electronic Tasbih)
            Container(
              key: const ValueKey('open-tasbih'),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ElectronicTasbihScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const FaIcon(
                            FontAwesomeIcons.fingerprint,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'عداد الذكر المطلق',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'افتح المسبحة الإلكترونية للتسبيح والذكر المطلق',
                                style: TextStyle(
                                  color: AppColors.goldLight,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Forward in RTL points left.
                        const FaIcon(
                          FontAwesomeIcons.chevronLeft,
                          color: Colors.white,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
