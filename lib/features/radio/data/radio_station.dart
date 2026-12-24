/// One live radio stream.
class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.url,
    required this.category,
    this.nameEn = '',
    this.subtitle,
    this.featured = false,
  });

  /// Stable id (used for favorites). Featured stations have fixed ids; the
  /// others use [RadioStation.keyForUrl].
  final String id;
  final String name;
  final String nameEn;
  final String url;

  /// Raw category from the source: quran, translation, tafseer, others,
  /// adhkar, roqyah, fatwas, biography_of_the_prophet (or `featured`).
  final String category;
  final String? subtitle;
  final bool featured;

  bool get isHls => url.toLowerCase().contains('.m3u8');

  /// Normalised identity of a stream URL, so that
  /// `https://backup.qurango.net/radio/x` and `https://qurango.net/radio/x/`
  /// are the same station.
  static String keyForUrl(String url) {
    var u = url.trim().toLowerCase();
    u = u.replaceFirst(RegExp(r'^[a-z]+://'), '');
    u = u.replaceFirst(RegExp(r'^(www\.|backup\.)'), '');
    u = u.replaceFirst(RegExp(r'[/;]+$'), '');
    return u;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'name_en': nameEn,
    'url': url,
    'category': category,
  };

  @override
  String toString() => 'RadioStation($id, $name, $category)';
}

/// Filter groups shown as chips. Each maps to one or more raw categories.
class RadioCategoryGroup {
  const RadioCategoryGroup(this.id, this.label, this.categories);

  final String id;
  final String label;
  final Set<String> categories;

  static const all = RadioCategoryGroup('all', 'الكل', {});
  static const favorites = RadioCategoryGroup('favorites', 'المفضلة', {});

  static const groups = <RadioCategoryGroup>[
    all,
    favorites,
    RadioCategoryGroup('quran', 'القراء', {'quran'}),
    RadioCategoryGroup('tafseer', 'التفسير', {'tafseer'}),
    RadioCategoryGroup('translation', 'الترجمات', {'translation'}),
    RadioCategoryGroup('biography', 'السيرة النبوية', {
      'biography_of_the_prophet',
    }),
    RadioCategoryGroup('adhkar', 'الأذكار والرقية', {'adhkar', 'roqyah'}),
    RadioCategoryGroup('others', 'متنوعة', {'others', 'fatwas', 'featured'}),
  ];

  bool matches(RadioStation s, Set<String> favoriteIds) {
    if (id == 'all') return true;
    if (id == 'favorites') return favoriteIds.contains(s.id);
    return categories.contains(s.category);
  }

  /// Arabic label of a raw category (used as a station subtitle).
  static String labelFor(String category) {
    switch (category) {
      case 'quran':
        return 'تلاوات';
      case 'translation':
        return 'ترجمة معاني القرآن';
      case 'tafseer':
        return 'تفسير';
      case 'biography_of_the_prophet':
        return 'السيرة النبوية';
      case 'adhkar':
        return 'أذكار';
      case 'roqyah':
        return 'رقية شرعية';
      case 'fatwas':
        return 'فتاوى';
      case 'featured':
        return 'بث مباشر';
      default:
        return 'متنوعة';
    }
  }
}
