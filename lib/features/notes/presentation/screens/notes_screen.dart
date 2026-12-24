import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/core/widgets/empty_state_widget.dart';
import 'package:islamic_daily_tracker/data/models/note_model.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/notes/providers/notes_providers.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(notesProvider);
    final hijriOffset = ref.watch(hijriOffsetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الملاحظات')),
      // Single add entry point (the duplicate app-bar button was removed).
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('notes_add'),
        tooltip: 'إضافة ملاحظة',
        onPressed: () => _showNoteDialog(context, ref),
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const FaIcon(
          FontAwesomeIcons.plus,
          size: 16,
          color: AppColors.textOnPrimary,
        ),
        label: const Text(
          'ملاحظة جديدة',
          style: TextStyle(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: notesAsync.when(
        data: (notes) {
          if (notes.isEmpty) {
            return EmptyStateWidget(
              icon: FontAwesomeIcons.solidNoteSticky.data,
              title: 'لا توجد ملاحظات بعد',
              subtitle:
                  'سجّل خواطرك، فوائدك الإيمانية، أو ما تود تذكّره لاحقاً',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 96),
            itemCount: notes.length,
            itemBuilder: (context, index) {
              final note = notes[index];
              return AppCard(
                key: ValueKey('note_${note.id}'),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 4, 12),
                onTap: () => _showNoteDialog(context, ref, note: note),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const FaIcon(
                            FontAwesomeIcons.solidNoteSticky,
                            color: AppColors.goldDark,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            note.title.isNotEmpty ? note.title : 'بدون عنوان',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          key: ValueKey('note_delete_${note.id}'),
                          icon: const FaIcon(
                            FontAwesomeIcons.trashCan,
                            color: AppColors.error,
                            size: 16,
                          ),
                          tooltip: 'حذف',
                          onPressed: () => _confirmDelete(context, ref, note),
                        ),
                      ],
                    ),
                    if (note.content.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: Text(
                          note.content,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.solidClock,
                          size: 11,
                          color: AppColors.textLight,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${AppDateUtils.formatHijriDate(note.updatedAt, offsetDays: hijriOffset)} • ${AppDateUtils.formatGregorianDate(note.updatedAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }

  void _showNoteDialog(BuildContext context, WidgetRef ref, {NoteModel? note}) {
    showDialog<void>(
      context: context,
      builder: (_) => _NoteDialog(note: note),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, NoteModel note) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الملاحظة؟'),
        content: Text('ستُحذف "${note.title}" نهائياً.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              ref.read(notesControllerProvider).deleteNote(note.id);
              Navigator.pop(ctx);
            },
            child: const Text('حذف الملاحظة'),
          ),
        ],
      ),
    );
  }
}

/// Add/edit note dialog: owns (and disposes) its controllers, shows a
/// validation message when both fields are empty, and blocks double submit.
class _NoteDialog extends ConsumerStatefulWidget {
  final NoteModel? note;

  const _NoteDialog({this.note});

  @override
  ConsumerState<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends ConsumerState<_NoteDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _contentController = TextEditingController(
      text: widget.note?.content ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    if (!NotesController.hasContent(title, content)) {
      setState(() => _error = 'اكتب عنواناً أو محتوى للملاحظة');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(notesControllerProvider)
          .saveNote(
            existingId: widget.note?.id,
            title: title.isEmpty ? 'ملاحظة' : title,
            content: content,
            createdAt: widget.note?.createdAt,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'تعذر الحفظ: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.note == null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          FaIcon(
            isNew ? FontAwesomeIcons.solidNoteSticky : FontAwesomeIcons.pen,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(isNew ? 'ملاحظة جديدة' : 'تعديل الملاحظة')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('note_title_field'),
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'العنوان',
                hintText: 'مثال: فائدة من قراءة اليوم',
              ),
              autofocus: isNew,
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('note_content_field'),
              controller: _contentController,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: 'المحتوى',
                hintText: 'اكتب ملاحظتك هنا...',
                alignLabelWithHint: true,
                errorText: _error,
                errorMaxLines: 2,
              ),
              onChanged: (_) => _clearError(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          key: const ValueKey('note_save'),
          onPressed: _saving ? null : _save,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
