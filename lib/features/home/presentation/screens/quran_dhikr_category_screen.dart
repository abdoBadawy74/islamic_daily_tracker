import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/quran_screen.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

class QuranDhikrCategoryScreen extends ConsumerWidget {
  const QuranDhikrCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 6),
              child: Text(
                'الأوراد والأذكار اليومية',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            // ورد القرآن - أذكار الصباح - أذكار المساء - أذكار النوم - الدعاء
            CategoryWorshipList(
              filter: (w) =>
                  w.category == 'quran' ||
                  w.category == 'azkar' ||
                  w.category == 'dua' ||
                  w.category == 'dhikr',
              onOpenFeatureBuilder: (w) => () => _openWorshipFeature(context, ref, w),
              openTooltipBuilder: (w) => 'فتح ${w.name}',
            ),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Text(
                'الذكر المطلق',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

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

  Future<void> _openWorshipFeature(
    BuildContext context,
    WidgetRef ref,
    WorshipModel worship,
  ) async {
    if (worship.category == 'quran') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const QuranScreen()),
      );
      return;
    }

    final categories = await ref.read(azkarCategoriesProvider.future);
    if (!context.mounted) return;

    String? targetCategoryName;
    if (worship.name.contains('الصباح')) {
      targetCategoryName = 'أذكار الصباح';
    } else if (worship.name.contains('المساء')) {
      targetCategoryName = 'أذكار المساء';
    } else if (worship.name.contains('النوم')) {
      targetCategoryName = 'أذكار النوم';
    } else if (worship.category == 'dua' || worship.name.contains('الدعاء')) {
      targetCategoryName = 'وِرْدُ السؤالات وجوامع الدعاء';
    }

    if (targetCategoryName != null) {
      final match = categories
          .where((c) => c.name == targetCategoryName)
          .firstOrNull;
      if (match != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AzkarDetailScreen(category: match)),
        );
        return;
      }
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AzkarScreen()),
    );
  }
}
