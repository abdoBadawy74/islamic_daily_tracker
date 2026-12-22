import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';

class PrayerCategoryScreen extends StatelessWidget {
  const PrayerCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الصلاة'),
        actions: [const AddWorshipAction(category: 'prayer')],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CategoryWorshipList(
              addCategory: 'prayer',
              filter: (w) => w.category == 'prayer',
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
