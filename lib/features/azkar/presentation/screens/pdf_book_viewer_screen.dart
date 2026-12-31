/// Metadata for the text-based Azkar books (bundled PDFs removed).
class PdfBookInfo {
  final String key;
  final String title;
  final String subtitle;

  const PdfBookInfo({
    required this.key,
    required this.title,
    required this.subtitle,
  });

  static const List<PdfBookInfo> defaultBooks = [
    PdfBookInfo(
      key: 'awrad_ahl_sunnah',
      title: 'أوراد أهل السنة والجماعة',
      subtitle: 'الأوراد والأذكار المأثورة من الكتاب والسنة',
    ),
    PdfBookInfo(
      key: 'mokhtasar_naseeha',
      title: 'مختصر النصيحة',
      subtitle: 'كتاب مختصر النصيحة في الأذكار والآداب',
    ),
    PdfBookInfo(
      key: 'hisn_almuslim',
      title: 'حصن المسلم',
      subtitle: 'من أذكار الكتاب والسنة — سعيد بن علي القحطاني',
    ),
  ];
}
