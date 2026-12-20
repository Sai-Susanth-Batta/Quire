import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/note_page.dart';

/// Persists each note page as `<appDocsDir>/pages/<page-uuid>.md`.
class LocalPagesStorage {
  LocalPagesStorage({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  final Directory? _baseDirectoryOverride;
  Directory? _cachedPagesDir;

  Future<Directory> _pagesDirectory() async {
    final cached = _cachedPagesDir;
    if (cached != null && await cached.exists()) {
      return cached;
    }

    final baseDir =
        _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
    final pagesDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}pages',
    );
    if (!await pagesDir.exists()) {
      await pagesDir.create(recursive: true);
    }
    _cachedPagesDir = pagesDir;
    return pagesDir;
  }

  Future<File> _fileForPage(String id) async {
    final dir = await _pagesDirectory();
    return File('${dir.path}${Platform.pathSeparator}$id.md');
  }

  Future<List<NotePage>> loadAllPages() async {
    final dir = await _pagesDirectory();
    final entities = await dir.list(followLinks: false).toList();
    final pages = <NotePage>[];

    for (final entity in entities) {
      if (entity is! File) continue;
      final fileName = entity.uri.pathSegments.isEmpty
          ? entity.path.split(Platform.pathSeparator).last
          : entity.uri.pathSegments.last;
      if (!fileName.endsWith('.md')) continue;
      final id = fileName.substring(0, fileName.length - 3);
      if (id.isEmpty) continue;

      final raw = await entity.readAsString();
      final stat = await entity.stat();
      pages.add(
        NotePage.fromMarkdownFile(
          id: id,
          raw: raw,
          fallbackTimestamp: stat.modified,
        ),
      );
    }

    pages.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return pages;
  }

  Future<void> savePage(NotePage page) async {
    final file = await _fileForPage(page.id);
    final contents = page.toMarkdownFile();
    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsString(contents, flush: true);
    try {
      await tempFile.rename(file.path);
    } on FileSystemException {
      await file.writeAsString(contents, flush: true);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }

  Future<void> deletePage(String id) async {
    final file = await _fileForPage(id);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
