import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/subject_item.dart';

/// Persists subjects metadata in `<appDocsDir>/meta/subjects.json` and stores
/// imported textbook PDFs under `<appDocsDir>/academics/<subject-id>/`.
class LocalSubjectsStorage {
  LocalSubjectsStorage({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final Directory? _baseDirectoryOverride;

  Future<Directory> _baseDirectory() async {
    return _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
  }

  Future<File> _subjectsFile() async {
    final baseDir = await _baseDirectory();
    final metaDir = Directory(_joinPath(<String>[baseDir.path, 'meta']));
    if (!await metaDir.exists()) {
      await metaDir.create(recursive: true);
    }
    return File(_joinPath(<String>[metaDir.path, 'subjects.json']));
  }

  Future<Directory> subjectDirectory(String subjectId) async {
    final baseDir = await _baseDirectory();
    final dir = Directory(
      _joinPath(<String>[baseDir.path, 'academics', subjectId]),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Resolves the local file path for a PDF stored inside a subject's folder.
  Future<File> pdfFileFor(String subjectId, String fileName) async {
    final dir = await subjectDirectory(subjectId);
    return File(_joinPath(<String>[dir.path, fileName]));
  }

  Future<List<SubjectItem>> loadSubjects() async {
    final file = await _subjectsFile();
    if (!await file.exists()) {
      return <SubjectItem>[];
    }

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return <SubjectItem>[];
    }

    final decoded = jsonDecode(raw);
    final List<dynamic> rawSubjects;
    if (decoded is Map<String, dynamic>) {
      final list = decoded['subjects'];
      rawSubjects = list is List<dynamic> ? list : const <dynamic>[];
    } else if (decoded is List<dynamic>) {
      rawSubjects = decoded;
    } else {
      return <SubjectItem>[];
    }

    final subjects = <SubjectItem>[];
    for (final item in rawSubjects) {
      if (item is Map<String, dynamic>) {
        final parsed = SubjectItem.fromJson(item);
        if (parsed.id.isNotEmpty) {
          subjects.add(parsed);
        }
      }
    }
    return subjects;
  }

  Future<void> saveSubjects(List<SubjectItem> subjects) async {
    final file = await _subjectsFile();
    final payload = <String, dynamic>{
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'subjects': subjects.map((s) => s.toJson()).toList(),
    };
    final contents = _prettyEncoder.convert(payload);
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

  /// Copies a local PDF file (from [sourcePath]) into
  /// `academics/<subjectId>/<safeUniqueFileName>.pdf` and returns the stored
  /// filename and absolute destination path.
  Future<({String fileName, String destinationPath})> importPdfFile({
    required String subjectId,
    required String sourcePath,
    required String originalName,
  }) async {
    final dir = await subjectDirectory(subjectId);
    final sanitized = _sanitizePdfFileName(originalName);
    var fileName = sanitized;
    var destination = File(_joinPath(<String>[dir.path, fileName]));

    if (await destination.exists()) {
      final stem = _basenameWithoutExtension(sanitized);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      fileName = '${stem}_$stamp.pdf';
      destination = File(_joinPath(<String>[dir.path, fileName]));
    }

    final source = File(sourcePath);
    await source.copy(destination.path);
    return (fileName: fileName, destinationPath: destination.path);
  }

  /// Writes picked PDF bytes directly into `academics/<subjectId>/` (helpful
  /// fallback on platforms where a content URI has no direct file path).
  Future<({String fileName, String destinationPath})> importPdfBytes({
    required String subjectId,
    required List<int> bytes,
    required String originalName,
  }) async {
    final dir = await subjectDirectory(subjectId);
    final sanitized = _sanitizePdfFileName(originalName);
    var fileName = sanitized;
    var destination = File(_joinPath(<String>[dir.path, fileName]));

    if (await destination.exists()) {
      final stem = _basenameWithoutExtension(sanitized);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      fileName = '${stem}_$stamp.pdf';
      destination = File(_joinPath(<String>[dir.path, fileName]));
    }

    await destination.writeAsBytes(bytes, flush: true);
    return (fileName: fileName, destinationPath: destination.path);
  }

  /// Removes a single PDF file inside `academics/<subjectId>/` (does NOT
  /// delete subject folders — safe delete keeps folders for Phase 4 Trash).
  Future<void> deletePdfFile(String subjectId, String fileName) async {
    final file = await pdfFileFor(subjectId, fileName);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Derives a readable display title from a `.pdf` filename.
  static String titleFromFileName(String originalName) {
    final base = _basenameWithoutExtension(originalName).trim();
    if (base.isEmpty) return 'Untitled PDF';
    return base.replaceAll(RegExp(r'[_]+'), ' ').trim();
  }

  static String _sanitizePdfFileName(String originalName) {
    final stem = _basenameWithoutExtension(originalName)
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final safeStem = stem.isEmpty ? 'document' : stem;
    return '$safeStem.pdf';
  }

  static String _basename(String filePath) {
    final segments = filePath.split(RegExp(r'[\\/]'));
    return segments.isEmpty ? filePath : segments.last;
  }

  static String _basenameWithoutExtension(String filePath) {
    final name = _basename(filePath);
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  static String _joinPath(List<String> parts) {
    return parts.join(Platform.pathSeparator);
  }
}
