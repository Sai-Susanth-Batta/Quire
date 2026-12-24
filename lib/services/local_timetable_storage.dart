import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/timetable.dart';

/// Persists timetable data at `<appDocsDir>/timetable.json` (mirrored 1:1 to
/// `Quire/timetable.json` on Google Drive).
class LocalTimetableStorage {
  LocalTimetableStorage({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  static const String fileName = 'timetable.json';
  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final Directory? _baseDirectoryOverride;

  Future<File> _timetableFile() async {
    final baseDir =
        _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
    if (!await baseDir.exists()) {
      await baseDir.create(recursive: true);
    }
    return File('${baseDir.path}${Platform.pathSeparator}$fileName');
  }

  Future<TimetableData> load() async {
    final file = await _timetableFile();
    if (!await file.exists()) {
      return TimetableData.empty();
    }

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return TimetableData.empty();
    }

    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return TimetableData.fromJson(decoded);
    }
    return TimetableData.empty();
  }

  Future<void> save(TimetableData data) async {
    final file = await _timetableFile();
    final encoded = _prettyEncoder.convert(data.toJson());
    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsString(encoded, flush: true);
    try {
      await tempFile.rename(file.path);
    } on FileSystemException {
      await file.writeAsString(encoded, flush: true);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }
}
