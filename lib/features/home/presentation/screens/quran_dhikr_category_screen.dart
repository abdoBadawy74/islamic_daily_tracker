import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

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
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'إضافة عبادة',
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) =>
                    const AddEditWorshipDialog(initialCategory: 'azkar'),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ورد القرآن - أذكار الصباح - أذكار المساء - أذكار النوم - الدعاء
            CategoryWorshipList(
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
                final matches =
                    categories.where((c) => c.name.trim() == name).toList();
                if (matches.isEmpty) return null;
                return () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AzkarDetailScreen(category: matches.first),
                    ),
                  );
                };
              },
            ),

            const SizedBox(height: 12),

            // عداد الذكر المطلق (Electronic Tasbih)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.emerald, AppColors.primaryDark],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.emerald.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ElectronicTasbihScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.fingerprint_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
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
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.white,
                          size: 16,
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
