import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

class PrayerCategoryScreen extends StatelessWidget {
  const PrayerCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الصلاة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'إضافة عبادة',
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) =>
                    const AddEditWorshipDialog(initialCategory: 'prayer'),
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
            // 1. الفرائض الخمس
            const PrayerTrackerWidget(),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Text(
                'السنن والنوافل والقيام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            // 2. تكبيرة الإحرام - النوافل - صلاة الضحى - القيام - الوتر
            CategoryWorshipList(
              filter: (w) => w.category == 'prayer',
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
