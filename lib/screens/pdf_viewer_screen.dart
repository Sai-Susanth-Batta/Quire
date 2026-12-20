import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../models/pdf_book.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Minimal cross-platform built-in PDF viewer (Android & Windows) using `pdfrx`
/// that opens at [PdfBook.lastPageRead] and auto-saves reading progress on page
/// change and close.
class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.book,
    required this.filePath,
    required this.onProgressChanged,
  });

  final PdfBook book;
  final String filePath;
  final Future<void> Function(int lastPageRead, int? totalPages)
  onProgressChanged;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  Timer? _saveDebounce;
  late int _currentPage;
  late int _totalPages;
  bool _fileExists = true;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.book.lastPageRead < 1 ? 1 : widget.book.lastPageRead;
    _totalPages = widget.book.totalPages;
    _fileExists = File(widget.filePath).existsSync();
  }

  void _scheduleSave(int page, {int? totalPages}) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), () {
      widget.onProgressChanged(page, totalPages ?? _totalPages);
    });
  }

  void _flushSave() {
    _saveDebounce?.cancel();
    widget.onProgressChanged(_currentPage, _totalPages > 0 ? _totalPages : null);
  }

  @override
  void dispose() {
    _flushSave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final pageText = _totalPages > 0
        ? 'p. $_currentPage / $_totalPages'
        : 'p. $_currentPage';

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            _flushSave();
            Navigator.of(context).pop();
          },
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          widget.book.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(QuireRadius.pill),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  pageText,
                  style: QuireTypography.mono(
                    color: colors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colors.border),
        ),
      ),
      body: !_fileExists
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(QuireRadius.card),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        size: 28,
                        color: colors.warning,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'PDF file not found',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'The local file ${widget.book.fileName} is missing from this device.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : PdfViewer.file(
              widget.filePath,
              initialPageNumber: _currentPage,
              params: PdfViewerParams(
                backgroundColor: colors.canvas,
                layoutStrategy: const SequentialPagesLayout(
                  margin: 12,
                  spacing: 10,
                ),
                onViewerReady: (document, controller) {
                  final total = document.pages.length;
                  if (!mounted) return;
                  final safePage = total > 0
                      ? _currentPage.clamp(1, total)
                      : _currentPage;
                  setState(() {
                    _totalPages = total;
                    _currentPage = safePage;
                  });
                  widget.onProgressChanged(safePage, total);
                },
                onPageChanged: (pageNumber) {
                  if (pageNumber == null || pageNumber < 1 || !mounted) return;
                  if (pageNumber == _currentPage) return;
                  setState(() => _currentPage = pageNumber);
                  _scheduleSave(pageNumber);
                },
              ),
            ),
    );
  }
}
