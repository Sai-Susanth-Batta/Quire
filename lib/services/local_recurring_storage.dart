import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/recurring_rule.dart';

/// Persists recurring task rules at `<appDocsDir>/meta/recurring.json`.
class LocalRecurringStorage {
  LocalRecurringStorage({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final Directory? _baseDirectoryOverride;

  Future<File> _recurringFile() async {
    final baseDir =
        _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
    final metaDir = Directory('${baseDir.path}${Platform.pathSeparator}meta');
    if (!await metaDir.exists()) {
      await metaDir.create(recursive: true);
    }
    return File('${metaDir.path}${Platform.pathSeparator}recurring.json');
  }

  Future<List<RecurringRule>> loadRules() async {
    final file = await _recurringFile();
    if (!await file.exists()) {
      return <RecurringRule>[];
    }

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return <RecurringRule>[];
    }

    final decoded = jsonDecode(raw);
    final List<dynamic> rawRules;
    if (decoded is Map<String, dynamic>) {
      final list = decoded['rules'];
      rawRules = list is List<dynamic> ? list : const <dynamic>[];
    } else if (decoded is List<dynamic>) {
      rawRules = decoded;
    } else {
      return <RecurringRule>[];
    }

    final rules = <RecurringRule>[];
    for (final item in rawRules) {
      if (item is Map<String, dynamic>) {
        final parsed = RecurringRule.fromJson(item);
        if (parsed.id.isNotEmpty) {
          rules.add(parsed);
        }
      }
    }
    return rules;
  }

  Future<void> saveRules(List<RecurringRule> rules) async {
    final file = await _recurringFile();
    final payload = <String, dynamic>{
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'rules': rules.map((rule) => rule.toJson()).toList(),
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
}
