import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class PdfBookInfo {
  final String key;
  final String title;
  final String subtitle;
  final String assetPath;

  const PdfBookInfo({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.assetPath,
  });

  static const List<PdfBookInfo> defaultBooks = [
    PdfBookInfo(
      key: 'awrad_ahl_sunnah',
      title: 'أوراد أهل السنة والجماعة',
      subtitle: 'الأوراد والأذكار المأثورة من الكتاب والسنة',
      assetPath: 'assets/books/awrad_ahl_sunnah.pdf',
    ),
    PdfBookInfo(
      key: 'mokhtasar_naseeha',
      title: 'مختصر النصيحة',
      subtitle: 'كتاب مختصر النصيحة في الأذكار والآداب',
      assetPath: 'assets/books/mokhtasar_naseeha.pdf',
    ),
    PdfBookInfo(
      key: 'hisn_almuslim',
      title: 'حصن المسلم',
      subtitle: 'من أذكار الكتاب والسنة — سعيد بن علي القحطاني',
      assetPath: 'assets/books/hisn_almuslim.pdf',
    ),
  ];

  static Future<File> localBookFile(String key) async {
    final dir = await getApplicationDocumentsDirectory();
    final booksDir = Directory('${dir.path}/books');
    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }
    return File('${booksDir.path}/$key.pdf');
  }
}

class PdfBookViewerScreen extends StatefulWidget {
  final PdfBookInfo book;

  const PdfBookViewerScreen({super.key, required this.book});

  @override
  State<PdfBookViewerScreen> createState() => _PdfBookViewerScreenState();
}

class _PdfBookViewerScreenState extends State<PdfBookViewerScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  File? _localFile;
  bool _hasAsset = false;
  bool _loading = true;
  int _currentPage = 1;
  int _totalPages = 0;

  @override
  void initState() {
    super.initState();
    _resolveBookSource();
  }

  Future<void> _resolveBookSource() async {
    setState(() => _loading = true);
    final local = await PdfBookInfo.localBookFile(widget.book.key);
    final localExists = await local.exists();

    bool assetExists = false;
    if (!localExists) {
      try {
        await rootBundle.load(widget.book.assetPath);
        assetExists = true;
      } catch (_) {
        assetExists = false;
      }
    }

    if (!mounted) return;
    setState(() {
      _localFile = localExists ? local : null;
      _hasAsset = assetExists;
      _loading = false;
    });
  }

  Future<void> _pickPdfFromDevice() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (files.isEmpty || files.first.path == null) return;

    final picked = File(files.first.path!);
    final target = await PdfBookInfo.localBookFile(widget.book.key);
    await picked.copy(target.path);

    if (!mounted) return;
    setState(() {
      _localFile = target;
      _hasAsset = false;
      _currentPage = 1;
      _totalPages = 0;
    });
  }

  @override
  void dispose() {
    _pdfController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title),
        actions: [
          if (_totalPages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '$_currentPage / $_totalPages',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.folder_open_rounded),
            tooltip: 'اختيار ملف PDF من الهاتف',
            onPressed: _pickPdfFromDevice,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _localFile != null
              ? SfPdfViewer.file(
                  _localFile!,
                  controller: _pdfController,
                  onDocumentLoaded: (details) {
                    setState(() => _totalPages = details.document.pages.count);
                  },
                  onPageChanged: (details) {
                    setState(() => _currentPage = details.newPageNumber);
                  },
                )
              : _hasAsset
                  ? SfPdfViewer.asset(
                      widget.book.assetPath,
                      controller: _pdfController,
                      onDocumentLoaded: (details) {
                        setState(
                            () => _totalPages = details.document.pages.count);
                      },
                      onPageChanged: (details) {
                        setState(() => _currentPage = details.newPageNumber);
                      },
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.picture_as_pdf_rounded,
                                size: 56,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              widget.book.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'اختر ملف PDF للكتاب من جهازك ليتم حفظه وفتحه بسلاسة داخل التطبيق',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 22),
                            ElevatedButton.icon(
                              onPressed: _pickPdfFromDevice,
                              icon: const Icon(Icons.upload_file_rounded),
                              label: const Text('اختيار ملف PDF من الهاتف'),
                            ),
                          ],
                        ),
                      ),
                    ),
    );
  }
}
