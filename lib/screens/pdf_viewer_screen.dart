import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../models/pdf_book.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Minimal cross-platform built-in PDF viewer (Android & Windows) using `pdfrx`
/// tuned for fluid continuous vertical scrolling, natural fling momentum,
/// responsive mouse-wheel movement, and zero rebuild jank while scrolling.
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
  /// Updates only the compact page pill in the AppBar so `PdfViewer.file`
  /// never rebuilds during fast swipes or flings.
  late final ValueNotifier<({int page, int total})> _pageState;
  late final PdfViewerParams _viewerParams;

  Timer? _saveDebounce;
  late int _currentPage;
  late int _totalPages;
  late int _lastSavedPage;
  late int _lastSavedTotal;
  bool _fileExists = true;
  bool _paramsInitialized = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.book.lastPageRead < 1 ? 1 : widget.book.lastPageRead;
    _totalPages = widget.book.totalPages;
    _lastSavedPage = _currentPage;
    _lastSavedTotal = _totalPages;
    _pageState = ValueNotifier<({int page, int total})>((
      page: _currentPage,
      total: _totalPages,
    ));
    _fileExists = File(widget.filePath).existsSync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_paramsInitialized) return;
    _paramsInitialized = true;

    final canvasColor = QuireColors.of(context).canvas;
    _viewerParams = PdfViewerParams(
      backgroundColor: canvasColor,
      layoutStrategy: const SequentialPagesLayout(
        margin: 12,
        spacing: 10,
      ),
      // Natural fluid vertical scroll physics & momentum on Android and desktop.
      scrollPhysics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      // Lower friction than InteractiveViewer's stiff default (0.0000135)
      // so quick vertical swipes glide cleanly with responsive inertia.
      interactionEndFrictionCoefficient: 0.0000028,
      // Responsive mouse-wheel scroll step on Windows (default is 0.2).
      scrollByMouseWheel: 0.65,
      onViewerReady: (document, controller) {
        final total = document.pages.length;
        if (!mounted) return;
        final safePage = total > 0 ? _currentPage.clamp(1, total) : _currentPage;
        _totalPages = total;
        _currentPage = safePage;
        _pageState.value = (page: safePage, total: total);
        _persistIfChanged(safePage, totalPages: total);
      },
      onPageChanged: (pageNumber) {
        if (pageNumber == null || pageNumber < 1 || !mounted) return;
        if (pageNumber == _currentPage) return;
        _currentPage = pageNumber;
        _pageState.value = (page: pageNumber, total: _totalPages);
        _scheduleSave(pageNumber);
      },
    );
  }

  void _scheduleSave(int page) {
    _saveDebounce?.cancel();
    // Wait until scrolling settles before writing JSON and notifying listeners.
    _saveDebounce = Timer(const Duration(milliseconds: 900), () {
      _persistIfChanged(page, totalPages: _totalPages > 0 ? _totalPages : null);
    });
  }

  void _flushSave() {
    _saveDebounce?.cancel();
    _persistIfChanged(
      _currentPage,
      totalPages: _totalPages > 0 ? _totalPages : null,
    );
  }

  void _persistIfChanged(int page, {int? totalPages}) {
    final effectiveTotal = (totalPages != null && totalPages > 0)
        ? totalPages
        : _totalPages;
    if (page == _lastSavedPage && effectiveTotal == _lastSavedTotal) {
      return;
    }
    _lastSavedPage = page;
    _lastSavedTotal = effectiveTotal;
    widget.onProgressChanged(page, effectiveTotal > 0 ? effectiveTotal : null);
  }

  @override
  void dispose() {
    _flushSave();
    _pageState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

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
                child: ValueListenableBuilder<({int page, int total})>(
                  valueListenable: _pageState,
                  builder: (context, state, _) => Text(
                    state.total > 0
                        ? 'p. ${state.page} / ${state.total}'
                        : 'p. ${state.page}',
                    style: QuireTypography.mono(
                      color: colors.textMuted,
                      fontSize: 11.5,
                    ),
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
              params: _viewerParams,
            ),
    );
  }
}
