import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';

class OtherWorshipsCategoryScreen extends StatelessWidget {
  const OtherWorshipsCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('عبادات أخرى'),
        actions: [const AddWorshipAction(category: 'general')],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // الصدقة - عمل خفي - جلسة الشروق - تنظيم الوقت - التوبة - المحاسبة اليومية - الشكر
            CategoryWorshipList(
              addCategory: 'general',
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
