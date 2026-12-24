import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class WorshipIcons {
  WorshipIcons._();

  /// Categories the user can pick in the add/edit dialog, in display order.
  static const List<String> selectableCategories = [
    'prayer',
    'fasting',
    'quran',
    'azkar',
    'dua',
    'charity',
    'knowledge',
    'general',
  ];

  /// Font Awesome (solid, free set) icon for a worship / azkar icon name
  /// stored in the DB. Unknown names fall back to a star.
  static FaIconData getFaIcon(String iconName) {
    switch (iconName.toLowerCase()) {
      case 'prayer':
        return FontAwesomeIcons.personPraying;
      case 'mosque':
        return FontAwesomeIcons.mosque;
      case 'sun':
        return FontAwesomeIcons.sun;
      case 'sunrise':
      case 'morning':
        return FontAwesomeIcons.cloudSun;
      case 'sunset':
        return FontAwesomeIcons.cloudMoon;
      case 'moon':
      case 'fasting':
        return FontAwesomeIcons.moon;
      case 'taraweeh':
        return FontAwesomeIcons.starAndCrescent;
      case 'quran':
      case 'tafsir':
        return FontAwesomeIcons.bookQuran;
      case 'book':
        return FontAwesomeIcons.bookOpen;
      case 'sleep':
        return FontAwesomeIcons.bed;
      case 'wakeup':
        return FontAwesomeIcons.bell;
      case 'hands':
      case 'dua':
      case 'dhikr':
        return FontAwesomeIcons.handsPraying;
      case 'heart':
        return FontAwesomeIcons.heart;
      case 'charity':
        return FontAwesomeIcons.handHoldingHeart;
      case 'secret':
        return FontAwesomeIcons.userSecret;
      case 'clock':
        return FontAwesomeIcons.hourglassHalf;
      case 'review':
        return FontAwesomeIcons.clipboardCheck;
      case 'knowledge':
        return FontAwesomeIcons.graduationCap;
      case 'misc':
        return FontAwesomeIcons.layerGroup;
      default:
        return FontAwesomeIcons.star;
    }
  }

  /// Raw [IconData] of [getFaIcon], kept for callers that still use the
  /// Material [Icon] widget. Prefer `FaIcon(WorshipIcons.getFaIcon(name))`.
  static IconData getIcon(String iconName) => getFaIcon(iconName).data;

  /// Icon representing a whole category.
  static FaIconData getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'prayer':
        return FontAwesomeIcons.personPraying;
      case 'fasting':
        return FontAwesomeIcons.moon;
      case 'quran':
        return FontAwesomeIcons.bookQuran;
      case 'azkar':
      case 'dhikr':
        return FontAwesomeIcons.handsPraying;
      case 'dua':
        return FontAwesomeIcons.handsHolding;
      case 'charity':
        return FontAwesomeIcons.handHoldingHeart;
      case 'knowledge':
        return FontAwesomeIcons.graduationCap;
      default:
        return FontAwesomeIcons.seedling;
    }
  }

  /// Default icon name stored for a new worship of [category].
  static String defaultIconNameFor(String category) {
    switch (category.toLowerCase()) {
      case 'prayer':
        return 'prayer';
      case 'fasting':
        return 'fasting';
      case 'quran':
        return 'quran';
      case 'azkar':
      case 'dhikr':
        return 'dhikr';
      case 'dua':
        return 'dua';
      case 'charity':
        return 'charity';
      case 'knowledge':
        return 'knowledge';
      default:
        return 'default';
    }
  }

  static Color getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'prayer':
        return const Color(0xFF2E7D32);
      case 'fasting':
        return const Color(0xFFE65100);
      case 'quran':
        return const Color(0xFF00897B);
      case 'azkar':
      case 'dhikr':
        return const Color(0xFFD4A843);
      case 'dua':
        return const Color(0xFF6D4C41);
      case 'charity':
        return const Color(0xFF1E88E5);
      case 'knowledge':
        return const Color(0xFF8E24AA);
      default:
        return const Color(0xFF546E7A);
    }
  }

  static String getCategoryArabicName(String category) {
    switch (category.toLowerCase()) {
      case 'prayer':
        return 'الصلاة والسنن';
      case 'fasting':
        return 'الصيام';
      case 'quran':
        return 'القرآن الكريم';
      case 'azkar':
      case 'dhikr':
        return 'الأذكار والتسبيح';
      case 'charity':
        return 'الصدقة والإنفاق';
      case 'knowledge':
        return 'العلم والتدبر';
      case 'dua':
        return 'الدعاء';
      default:
        return 'عادات إيمانية';
    }
  }
}
