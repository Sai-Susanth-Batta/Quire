import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/note_page.dart';
import '../services/local_pages_storage.dart';

/// State controller for Notion-style Markdown pages stored under `pages/<uuid>.md`.
class PagesProvider extends ChangeNotifier {
  PagesProvider({
    LocalPagesStorage? storage,
    Uuid? uuid,
    DateTime Function()? clock,
  }) : _storage = storage ?? LocalPagesStorage(),
       _uuid = uuid ?? const Uuid(),
       _clock = clock ?? DateTime.now;

  /// Optional callback fired after a page saves or deletes on disk.
  VoidCallback? onDataChanged;

  final LocalPagesStorage _storage;
  final Uuid _uuid;
  final DateTime Function() _clock;

  Timer? _saveDebounce;
  NotePage? _pendingSave;
  bool _disposed = false;
  bool _isLoading = true;
  bool _mobileEditorOpen = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _selectedPageId;
  List<NotePage> _pages = const <NotePage>[];

  List<NotePage> get pages => List.unmodifiable(_pages);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasPendingSave => _pendingSave != null;
  bool get mobileEditorOpen => _mobileEditorOpen;
  String? get errorMessage => _errorMessage;
  String? get selectedPageId => _selectedPageId;

  NotePage? get selectedPage {
    final id = _selectedPageId;
    if (id == null) return null;
    for (final page in _pages) {
      if (page.id == id) return page;
    }
    return null;
  }

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      _pages = await _storage.loadAllPages();
      if (_pages.isNotEmpty && _selectedPageId == null) {
        _selectedPageId = _pages.first.id;
      }
    } on Object catch (error) {
      _errorMessage = 'Could not load pages: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<NotePage?> createPage({
    String title = 'Untitled',
    String content = '',
    bool openEditor = true,
  }) async {
    await flushPendingSave();
    final nowUtc = _clock().toUtc();
    final trimmedTitle = title.trim().isEmpty ? 'Untitled' : title.trim();
    final page = NotePage(
      id: _uuid.v4(),
      title: trimmedTitle,
      content: content,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    try {
      await _storage.savePage(page);
      _pages = <NotePage>[page, ..._pages];
      _selectedPageId = page.id;
      _mobileEditorOpen = openEditor;
      _errorMessage = null;
      _notifySafely();
      onDataChanged?.call();
      return page;
    } on Object catch (error) {
      _errorMessage = 'Could not create page: $error';
      _notifySafely();
      return null;
    }
  }

  Future<void> selectPage(String id, {bool openEditor = true}) async {
    await flushPendingSave();
    if (!_pages.any((page) => page.id == id)) return;
    _selectedPageId = id;
    _mobileEditorOpen = openEditor;
    _notifySafely();
  }

  Future<void> closeMobileEditor() async {
    await flushPendingSave();
    _mobileEditorOpen = false;
    _notifySafely();
  }

  Future<void> renamePage(String id, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    final index = _pages.indexWhere((page) => page.id == id);
    if (index == -1) return;

    final updated = _pages[index].copyWith(
      title: trimmed,
      updatedAt: _clock().toUtc(),
    );
    _replaceAndSort(updated);
    _pendingSave = null;
    _saveDebounce?.cancel();
    await _saveImmediately(updated);
  }

  /// Updates the active page in memory immediately and debounces disk writes.
  void updatePageDraft(
    String id, {
    String? title,
    String? content,
  }) {
    final index = _pages.indexWhere((page) => page.id == id);
    if (index == -1) return;

    final current = _pages[index];
    final nextTitle = title ?? current.title;
    final nextContent = content ?? current.content;
    if (nextTitle == current.title && nextContent == current.content) return;

    final updated = current.copyWith(
      title: nextTitle.trim().isEmpty ? 'Untitled' : nextTitle,
      content: nextContent,
      updatedAt: _clock().toUtc(),
    );
    _replaceAndSort(updated);
    _pendingSave = updated;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 450), () {
      flushPendingSave();
    });
    _notifySafely();
  }

  Future<void> flushPendingSave() async {
    _saveDebounce?.cancel();
    final pending = _pendingSave;
    if (pending == null) return;
    _pendingSave = null;
    await _saveImmediately(pending);
  }

  Future<void> deletePage(String id) async {
    if (_pendingSave?.id == id) {
      _saveDebounce?.cancel();
      _pendingSave = null;
    }

    try {
      await _storage.deletePage(id);
      _pages = _pages.where((page) => page.id != id).toList();
      if (_selectedPageId == id) {
        _selectedPageId = _pages.isNotEmpty ? _pages.first.id : null;
        _mobileEditorOpen = false;
      }
      _errorMessage = null;
      _notifySafely();
      onDataChanged?.call();
    } on Object catch (error) {
      _errorMessage = 'Could not delete page: $error';
      _notifySafely();
    }
  }

  void _replaceAndSort(NotePage updated) {
    final next = _pages.map((p) => p.id == updated.id ? updated : p).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _pages = next;
  }

  Future<void> _saveImmediately(NotePage page) async {
    _isSaving = true;
    _notifySafely();
    try {
      await _storage.savePage(page);
      _errorMessage = null;
      onDataChanged?.call();
    } on Object catch (error) {
      _errorMessage = 'Could not save page: $error';
    } finally {
      _isSaving = false;
      _notifySafely();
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
    _saveDebounce?.cancel();
    final pending = _pendingSave;
    if (pending != null) {
      _storage.savePage(pending);
    }
    super.dispose();
  }
}
