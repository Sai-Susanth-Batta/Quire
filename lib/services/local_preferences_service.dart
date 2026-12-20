import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Persisted local preferences for theme, sync metadata, and morning reminder.
@immutable
class QuirePreferences {
  const QuirePreferences({
    this.themeMode = ThemeMode.dark,
    this.morningReminderEnabled = true,
    this.morningReminderTime = '09:00',
    this.lastSyncedAt,
    this.driveAccountEmail,
  });

  final ThemeMode themeMode;
  final bool morningReminderEnabled;
  final String morningReminderTime;
  final DateTime? lastSyncedAt;
  final String? driveAccountEmail;

  QuirePreferences copyWith({
    ThemeMode? themeMode,
    bool? morningReminderEnabled,
    String? morningReminderTime,
    Object? lastSyncedAt = _sentinel,
    Object? driveAccountEmail = _sentinel,
  }) {
    return QuirePreferences(
      themeMode: themeMode ?? this.themeMode,
      morningReminderEnabled:
          morningReminderEnabled ?? this.morningReminderEnabled,
      morningReminderTime: morningReminderTime ?? this.morningReminderTime,
      lastSyncedAt: identical(lastSyncedAt, _sentinel)
          ? this.lastSyncedAt
          : lastSyncedAt as DateTime?,
      driveAccountEmail: identical(driveAccountEmail, _sentinel)
          ? this.driveAccountEmail
          : driveAccountEmail as String?,
    );
  }
}

/// Persists local preferences in `<appDocsDir>/meta/preferences.json`.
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

  Future<QuirePreferences> loadPreferences() async {
    try {
      final file = await _preferencesFile();
      if (!await file.exists()) {
        return const QuirePreferences();
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return const QuirePreferences();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final modeStr = decoded['themeMode'];
        final mode = modeStr == 'light' ? ThemeMode.light : ThemeMode.dark;
        final morningEnabled = decoded['morningReminderEnabled'] is bool
            ? decoded['morningReminderEnabled'] as bool
            : true;
        final rawMorningTime = decoded['morningReminderTime'];
        final morningTime =
            rawMorningTime is String && rawMorningTime.isNotEmpty
            ? rawMorningTime
            : '09:00';
        final rawSynced = decoded['lastSyncedAt'];
        final lastSynced = rawSynced is String && rawSynced.isNotEmpty
            ? DateTime.tryParse(rawSynced)?.toUtc()
            : null;
        final rawEmail = decoded['driveAccountEmail'];
        final email = rawEmail is String && rawEmail.isNotEmpty
            ? rawEmail
            : null;

        return QuirePreferences(
          themeMode: mode,
          morningReminderEnabled: morningEnabled,
          morningReminderTime: morningTime,
          lastSyncedAt: lastSynced,
          driveAccountEmail: email,
        );
      }
    } on Object {
      // Fall back calmly to defaults if unreadable.
    }
    return const QuirePreferences();
  }

  Future<void> savePreferences(QuirePreferences prefs) async {
    final file = await _preferencesFile();
    final payload = <String, dynamic>{
      'themeMode': prefs.themeMode == ThemeMode.light ? 'light' : 'dark',
      'morningReminderEnabled': prefs.morningReminderEnabled,
      'morningReminderTime': prefs.morningReminderTime,
      if (prefs.lastSyncedAt != null)
        'lastSyncedAt': prefs.lastSyncedAt!.toUtc().toIso8601String(),
      if (prefs.driveAccountEmail != null &&
          prefs.driveAccountEmail!.isNotEmpty)
        'driveAccountEmail': prefs.driveAccountEmail,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
  }

  Future<ThemeMode> loadThemeMode() async => (await loadPreferences()).themeMode;

  Future<void> saveThemeMode(ThemeMode mode) async {
    final current = await loadPreferences();
    await savePreferences(current.copyWith(themeMode: mode));
  }
}

const Object _sentinel = Object();
