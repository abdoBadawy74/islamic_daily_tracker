import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/utils/quran_number_input.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';

class LogReadingDialog extends ConsumerStatefulWidget {
  final int? initialSurahNumber;

  const LogReadingDialog({super.key, this.initialSurahNumber});

  @override
  ConsumerState<LogReadingDialog> createState() => _LogReadingDialogState();
}

class _LogReadingDialogState extends ConsumerState<LogReadingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pagesController = TextEditingController(text: '1');
  final _ayahController = TextEditingController();
  final _notesController = TextEditingController();
  late int _selectedSurahNumber;
  bool _saving = false;

  SurahInfo get _selectedSurah => QuranData.surahs.firstWhere(
        (s) => s.number == _selectedSurahNumber,
        orElse: () => QuranData.surahs.first,
      );

  @override
  void initState() {
    super.initState();
    _selectedSurahNumber = widget.initialSurahNumber ?? 1;
  }

  @override
  void dispose() {
    _pagesController.dispose();
    _ayahController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          FaIcon(FontAwesomeIcons.bookQuran, color: AppColors.primary, size: 20),
          SizedBox(width: 12),
          Flexible(child: Text('تسجيل ورد القراءة')),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Quarters Read Input
              TextFormField(
                controller: _pagesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'عدد الأرباع المقروءة اليوم *',
                  prefixIcon: _FieldIcon(FontAwesomeIcons.layerGroup),
                  suffixText: 'ربع',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'يرجى إدخال عدد الأرباع';
                  final n = QuranNumberInput.parseInt(val);
                  if (n == null || n <= 0) return 'يرجى إدخال رقم صحيح أكبر من ٠';
                  // A full khatma is 240 quarters; anything larger is a typo.
                  if (n > 240) return 'الحد الأقصى ٢٤٠ ربعًا (ختمة كاملة)';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Surah Dropdown
              DropdownButtonFormField<int>(
                initialValue: _selectedSurahNumber,
                decoration: const InputDecoration(
                  labelText: 'السورة',
                  prefixIcon: _FieldIcon(FontAwesomeIcons.bookOpen),
                ),
                isExpanded: true,
                items: QuranData.surahs.map((s) {
                  return DropdownMenuItem(
                    value: s.number,
                    child: Text(
                      '${s.number}. سورة ${s.nameArabic}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedSurahNumber = val);
                    // Re-validate the ayah field against the new surah.
                    if (_ayahController.text.trim().isNotEmpty) {
                      _formKey.currentState?.validate();
                    }
                  }
                },
              ),
              const SizedBox(height: 14),

              // Ayah reached
              TextFormField(
                controller: _ayahController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'رقم آخر آية وصلت إليها (اختياري)',
                  helperText:
                      'سورة ${_selectedSurah.nameArabic}: ١ - ${_selectedSurah.ayahCount}',
                  prefixIcon: const _FieldIcon(FontAwesomeIcons.hashtag),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return null;
                  final n = QuranNumberInput.parseInt(val);
                  final max = _selectedSurah.ayahCount;
                  if (n == null || n < 1 || n > max) {
                    return 'رقم الآية يجب أن يكون بين ١ و $max';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Notes
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات أو تدبرات (اختياري)',
                  prefixIcon: _FieldIcon(FontAwesomeIcons.solidNoteSticky),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _saveReading,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('تسجيل'),
        ),
      ],
    );
  }

  Future<void> _saveReading() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    final pages = QuranNumberInput.parseInt(_pagesController.text)!;
    final ayah = QuranNumberInput.parseInt(_ayahController.text);
    final notes = _notesController.text.trim();
    final surah = _selectedSurah;

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref.read(quranActionsProvider).logReading(
            pagesRead: pages,
            surahNumber: surah.number,
            surahName: surah.nameArabic,
            ayahNumber: ayah,
            notes: notes.isNotEmpty ? notes : null,
          );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('تعذر حفظ القراءة، حاول مرة أخرى')),
      );
      return;
    }

    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('بارك الله فيك، تم تسجيل قراءة $pages ربع من سورة ${surah.nameArabic}'),
        backgroundColor: AppColors.primary,
      ),
    );
  }
}

class _FieldIcon extends StatelessWidget {
  final FaIconData icon;

  const _FieldIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      child: Center(
        child: FaIcon(icon, size: 16, color: AppColors.primary),
      ),
    );
  }
}
