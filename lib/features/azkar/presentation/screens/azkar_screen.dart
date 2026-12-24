import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/book_chapters_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/pdf_book_viewer_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/azkar_tiles.dart';

class AzkarScreen extends StatelessWidget {
  const AzkarScreen({super.key});

  static FaIconData bookIcon(String key) {
    switch (key) {
      case 'awrad_ahl_sunnah':
        return FontAwesomeIcons.handsPraying;
      case 'mokhtasar_naseeha':
        return FontAwesomeIcons.bookOpenReader;
      case 'hisn_almuslim':
        return FontAwesomeIcons.shieldHalved;
      default:
        return FontAwesomeIcons.bookOpen;
    }
  }

  void _openTasbih(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ElectronicTasbihScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار والأدعية'),
        actions: [
          Builder(
            builder: (ctx) => Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                key: const ValueKey('azkar_open_tasbih'),
                style: TextButton.styleFrom(
                  foregroundColor: IconTheme.of(ctx).color,
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const FaIcon(FontAwesomeIcons.fingerprint, size: 18),
                label: const Text(
                  'المسبحة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () => _openTasbih(context),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
        children: [
          const _Intro(),
          const _SectionLabel('كتب الأذكار'),
          for (final book in PdfBookInfo.defaultBooks)
            AppCard(
              key: ValueKey('azkar_book_${book.key}'),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: const EdgeInsets.all(16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BookChaptersScreen(book: book),
                  ),
                );
              },
              child: Row(
                children: [
                  AzkarIconTile(icon: bookIcon(book.key)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          book.subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const ForwardChevron(),
                ],
              ),
            ),
          const _SectionLabel('أدوات'),
          AppCard(
            key: const ValueKey('azkar_tasbih_card'),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.all(16),
            onTap: () => _openTasbih(context),
            child: const Row(
              children: [
                AzkarIconTile(
                  icon: FontAwesomeIcons.fingerprint,
                  color: AppColors.emerald,
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'المسبحة الإلكترونية',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'عدّاد تسبيح بهدف قابل للتعديل ويُحفظ تلقائياً',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                ForwardChevron(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          FaIcon(
            FontAwesomeIcons.handsPraying,
            color: AppColors.goldLight,
            size: 22,
          ),
          SizedBox(width: 16),
          Expanded(
            child: Text(
              '﴿أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ﴾',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
