import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';

class OtherWorshipsCategoryScreen extends StatelessWidget {
  const OtherWorshipsCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('عبادات أخرى'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 6),
              child: Text(
                'الأعمال الصالحة والمحاسبة',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            // الصدقة - عمل خفي - جلسة الشروق - تنظيم الوقت - التوبة - المحاسبة اليومية - الشكر
            CategoryWorshipList(
              filter: (w) => !const [
                'prayer',
                'fasting',
                'quran',
                'azkar',
                'dua',
                'dhikr',
              ].contains(w.category),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
