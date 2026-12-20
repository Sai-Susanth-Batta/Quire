import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Persists minimal Phase 1 UI preferences (theme mode) in a local JSON file
/// without requiring additional packages.
class LocalPreferencesService {
  LocalPreferencesService({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  final Directory? _baseDirectoryOverride;

  Future<File> _preferencesFile() async {
    final baseDir =
        _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
    final metaDir = Directory('${baseDir.path}${Platform.pathSeparator}meta');
    if (!await metaDir.exists()) {
      await metaDir.create(recursive: true);
    }
    return File('${metaDir.path}${Platform.pathSeparator}preferences.json');
  }

  Future<ThemeMode> loadThemeMode() async {
    try {
      final file = await _preferencesFile();
      if (!await file.exists()) {
        return ThemeMode.dark;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return ThemeMode.dark;
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final mode = decoded['themeMode'];
        if (mode == 'light') return ThemeMode.light;
        if (mode == 'dark') return ThemeMode.dark;
      }
    } on Object {
      // Fall back calmly to the default Obsidian Sage theme if unreadable.
    }
    return ThemeMode.dark;
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final file = await _preferencesFile();
    final payload = <String, dynamic>{
      'themeMode': mode == ThemeMode.light ? 'light' : 'dark',
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
  }
}
