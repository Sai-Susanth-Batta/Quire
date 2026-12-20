import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/pdf_book.dart';
import '../models/resource_link.dart';
import '../models/subject_item.dart';
import '../services/link_parser.dart';
import '../services/local_subjects_storage.dart';

/// State controller for Academics: subject CRUD, archiving, safe trash delete,
/// syllabus/resource links, and local textbook PDFs with auto-saved progress.
class AcademicsProvider extends ChangeNotifier {
  AcademicsProvider({
    LocalSubjectsStorage? storage,
    Uuid? uuid,
    DateTime Function()? clock,
  }) : _storage = storage ?? LocalSubjectsStorage(),
       _uuid = uuid ?? const Uuid(),
       _clock = clock ?? DateTime.now;

  /// Optional callback fired after subjects metadata persists to disk.
  VoidCallback? onDataChanged;

  final LocalSubjectsStorage _storage;
  final Uuid _uuid;
  final DateTime Function() _clock;

  bool _disposed = false;
  bool _isLoading = true;
  bool _showArchived = false;
  bool _mobileDetailOpen = false;
  String? _selectedSubjectId;
  String? _errorMessage;
  List<SubjectItem> _subjects = const <SubjectItem>[];

  LocalSubjectsStorage get storage => _storage;
  bool get isLoading => _isLoading;
  bool get showArchived => _showArchived;
  bool get mobileDetailOpen => _mobileDetailOpen;
  String? get selectedSubjectId => _selectedSubjectId;
  String? get errorMessage => _errorMessage;

  /// All non-trashed subjects (used by Global Search).
  List<SubjectItem> get allVisibleSubjects =>
      _subjects.where((s) => !s.trashed).toList();

  List<SubjectItem> get activeSubjects =>
      _subjects.where((s) => !s.trashed && !s.archived).toList();

  List<SubjectItem> get archivedSubjects =>
      _subjects.where((s) => !s.trashed && s.archived).toList();

  List<SubjectItem> get displayedSubjects =>
      _showArchived ? archivedSubjects : activeSubjects;

  SubjectItem? get selectedSubject {
    final id = _selectedSubjectId;
    if (id == null) return null;
    for (final subject in _subjects) {
      if (subject.id == id && !subject.trashed) return subject;
    }
    return null;
  }

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      _subjects = await _storage.loadSubjects();
      final actives = activeSubjects;
      if (_selectedSubjectId == null && actives.isNotEmpty) {
        _selectedSubjectId = actives.first.id;
      }
    } on Object catch (error) {
      _errorMessage = 'Could not load subjects: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  void setShowArchived(bool value) {
    if (_showArchived == value) return;
    _showArchived = value;
    final list = displayedSubjects;
    if (!_mobileDetailOpen) {
      _selectedSubjectId = list.isNotEmpty ? list.first.id : null;
    }
    _notifySafely();
  }

  void selectSubject(String id, {bool openDetail = true}) {
    SubjectItem? target;
    for (final s in _subjects) {
      if (s.id == id && !s.trashed) {
        target = s;
        break;
      }
    }
    if (target == null) return;

    _showArchived = target.archived;
    _selectedSubjectId = id;
    _mobileDetailOpen = openDetail;
    _notifySafely();
  }

  void closeMobileDetail() {
    if (!_mobileDetailOpen) return;
    _mobileDetailOpen = false;
    _notifySafely();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  Future<SubjectItem?> createSubject({
    required String name,
    String code = '',
    String description = '',
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return null;

    final nowUtc = _clock().toUtc();
    final subject = SubjectItem(
      id: _uuid.v4(),
      name: trimmedName,
      code: code.trim(),
      description: description.trim(),
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    final next = <SubjectItem>[subject, ..._subjects];
    final saved = await _persistSubjects(next);
    if (!saved) return null;

    _showArchived = false;
    _selectedSubjectId = subject.id;
    _mobileDetailOpen = true;
    _notifySafely();
    return subject;
  }

  Future<void> updateSubject(
    SubjectItem subject, {
    required String name,
    required String code,
    required String description,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;

    await _mutateSubject(
      subject.id,
      (current) => current.copyWith(
        name: trimmedName,
        code: code.trim(),
        description: description.trim(),
        updatedAt: _clock().toUtc(),
      ),
    );
  }

  Future<void> toggleArchiveSubject(String id) async {
    final index = _subjects.indexWhere((s) => s.id == id && !s.trashed);
    if (index == -1) return;

    final current = _subjects[index];
    final nextArchived = !current.archived;
    final next = List<SubjectItem>.of(_subjects);
    next[index] = current.copyWith(
      archived: nextArchived,
      updatedAt: _clock().toUtc(),
    );

    final saved = await _persistSubjects(next);
    if (!saved) return;

    if (_selectedSubjectId == id && nextArchived != _showArchived) {
      final remaining = displayedSubjects;
      _selectedSubjectId = remaining.isNotEmpty ? remaining.first.id : null;
      _mobileDetailOpen = false;
      _notifySafely();
    }
  }

  /// Safe delete: marks [trashed] = `true` with [deletedAt] timestamp while
  /// leaving `academics/<subject-id>/` untouched on disk for Phase 4 Drive Trash.
  Future<void> trashSubject(String id) async {
    final index = _subjects.indexWhere((s) => s.id == id && !s.trashed);
    if (index == -1) return;

    final nowUtc = _clock().toUtc();
    final next = List<SubjectItem>.of(_subjects);
    next[index] = next[index].copyWith(
      trashed: true,
      deletedAt: nowUtc,
      updatedAt: nowUtc,
    );

    final saved = await _persistSubjects(next);
    if (!saved) return;

    if (_selectedSubjectId == id) {
      final remaining = displayedSubjects;
      _selectedSubjectId = remaining.isNotEmpty ? remaining.first.id : null;
      _mobileDetailOpen = false;
      _notifySafely();
    }
  }

  Future<void> addLink(
    String subjectId, {
    required String title,
    required String url,
  }) async {
    final trimmedTitle = title.trim();
    final normalizedUrl = LinkParser.normalizeUrl(url);
    if (trimmedTitle.isEmpty || url.trim().isEmpty) return;

    final nowUtc = _clock().toUtc();
    final link = ResourceLink(
      id: _uuid.v4(),
      title: trimmedTitle,
      url: normalizedUrl,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        links: <ResourceLink>[...current.links, link],
        updatedAt: nowUtc,
      ),
    );
  }

  Future<void> updateLink(
    String subjectId,
    ResourceLink link, {
    required String title,
    required String url,
  }) async {
    final trimmedTitle = title.trim();
    final normalizedUrl = LinkParser.normalizeUrl(url);
    if (trimmedTitle.isEmpty || url.trim().isEmpty) return;

    final nowUtc = _clock().toUtc();
    await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        links: current.links
            .map(
              (item) => item.id == link.id
                  ? item.copyWith(
                      title: trimmedTitle,
                      url: normalizedUrl,
                      updatedAt: nowUtc,
                    )
                  : item,
            )
            .toList(),
        updatedAt: nowUtc,
      ),
    );
  }

  Future<void> deleteLink(String subjectId, String linkId) async {
    await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        links: current.links.where((item) => item.id != linkId).toList(),
        updatedAt: _clock().toUtc(),
      ),
    );
  }

  Future<PdfBook?> addPdfFromFile({
    required String subjectId,
    required String sourcePath,
    required String originalName,
    String? title,
    int initialTotalPages = 0,
  }) async {
    try {
      final imported = await _storage.importPdfFile(
        subjectId: subjectId,
        sourcePath: sourcePath,
        originalName: originalName,
      );
      return await _registerImportedPdf(
        subjectId: subjectId,
        fileName: imported.fileName,
        title: title ?? LocalSubjectsStorage.titleFromFileName(originalName),
        totalPages: initialTotalPages,
      );
    } on Object catch (error) {
      _errorMessage = 'Could not import PDF: $error';
      _notifySafely();
      return null;
    }
  }

  Future<PdfBook?> addPdfFromBytes({
    required String subjectId,
    required List<int> bytes,
    required String originalName,
    String? title,
    int initialTotalPages = 0,
  }) async {
    try {
      final imported = await _storage.importPdfBytes(
        subjectId: subjectId,
        bytes: bytes,
        originalName: originalName,
      );
      return await _registerImportedPdf(
        subjectId: subjectId,
        fileName: imported.fileName,
        title: title ?? LocalSubjectsStorage.titleFromFileName(originalName),
        totalPages: initialTotalPages,
      );
    } on Object catch (error) {
      _errorMessage = 'Could not import PDF: $error';
      _notifySafely();
      return null;
    }
  }

  Future<PdfBook?> _registerImportedPdf({
    required String subjectId,
    required String fileName,
    required String title,
    required int totalPages,
  }) async {
    final nowUtc = _clock().toUtc();
    final book = PdfBook(
      id: _uuid.v4(),
      subjectId: subjectId,
      title: title.trim().isEmpty ? 'Untitled PDF' : title.trim(),
      fileName: fileName,
      lastPageRead: 1,
      totalPages: totalPages < 0 ? 0 : totalPages,
      addedAt: nowUtc,
      updatedAt: nowUtc,
    );

    final saved = await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        books: <PdfBook>[...current.books, book],
        updatedAt: nowUtc,
      ),
    );
    return saved ? book : null;
  }

  Future<void> renamePdfBook(
    String subjectId,
    String bookId,
    String newTitle,
  ) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    final nowUtc = _clock().toUtc();
    await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        books: current.books
            .map(
              (book) => book.id == bookId
                  ? book.copyWith(title: trimmed, updatedAt: nowUtc)
                  : book,
            )
            .toList(),
        updatedAt: nowUtc,
      ),
    );
  }

  /// Auto-saves the latest viewed page and total page count for [bookId].
  Future<void> updateReadingProgress({
    required String subjectId,
    required String bookId,
    required int lastPageRead,
    int? totalPages,
  }) async {
    final subjectIndex = _subjects.indexWhere((s) => s.id == subjectId);
    if (subjectIndex == -1) return;

    final subject = _subjects[subjectIndex];
    final bookIndex = subject.books.indexWhere((b) => b.id == bookId);
    if (bookIndex == -1) return;

    final existing = subject.books[bookIndex];
    final nextTotal = (totalPages != null && totalPages > 0)
        ? totalPages
        : existing.totalPages;
    final clampedPage = nextTotal > 0
        ? lastPageRead.clamp(1, nextTotal)
        : (lastPageRead < 1 ? 1 : lastPageRead);

    if (clampedPage == existing.lastPageRead &&
        nextTotal == existing.totalPages) {
      return;
    }

    final nowUtc = _clock().toUtc();
    final updatedBooks = List<PdfBook>.of(subject.books);
    updatedBooks[bookIndex] = existing.copyWith(
      lastPageRead: clampedPage,
      totalPages: nextTotal,
      updatedAt: nowUtc,
    );

    final nextSubjects = List<SubjectItem>.of(_subjects);
    nextSubjects[subjectIndex] = subject.copyWith(
      books: updatedBooks,
      updatedAt: nowUtc,
    );
    await _persistSubjects(nextSubjects);
  }

  Future<void> removePdfBook(String subjectId, PdfBook book) async {
    final saved = await _mutateSubject(
      subjectId,
      (current) => current.copyWith(
        books: current.books.where((b) => b.id != book.id).toList(),
        updatedAt: _clock().toUtc(),
      ),
    );
    if (!saved) return;

    try {
      await _storage.deletePdfFile(subjectId, book.fileName);
    } on Object {
      // Metadata was already updated; ignore missing file cleanup issues.
    }
  }

  Future<File> resolvePdfFile(PdfBook book) {
    return _storage.pdfFileFor(book.subjectId, book.fileName);
  }

  Future<bool> _mutateSubject(
    String subjectId,
    SubjectItem Function(SubjectItem current) transform,
  ) async {
    final index = _subjects.indexWhere(
      (s) => s.id == subjectId && !s.trashed,
    );
    if (index == -1) return false;

    final next = List<SubjectItem>.of(_subjects);
    next[index] = transform(next[index]);
    return _persistSubjects(next);
  }

  Future<bool> _persistSubjects(List<SubjectItem> next) async {
    try {
      await _storage.saveSubjects(next);
      _subjects = next;
      _errorMessage = null;
      _notifySafely();
      onDataChanged?.call();
      return true;
    } on Object catch (error) {
      _errorMessage = 'Could not save subjects: $error';
      _notifySafely();
      return false;
    }
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
