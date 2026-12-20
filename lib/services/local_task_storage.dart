import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/task_item.dart';
import 'logical_date_service.dart';

/// Compact per-day task indicators rendered on the Calendar grid.
@immutable
class DateTaskSummary {
  const DateTaskSummary({
    required this.dateKey,
    required this.totalCount,
    required this.activeCount,
    required this.hasDeadline,
  });

  final String dateKey;
  final int totalCount;
  final int activeCount;
  final bool hasDeadline;

  bool get hasAny => totalCount > 0;
  bool get hasActive => activeCount > 0;
  bool get allCompleted => totalCount > 0 && activeCount == 0;
}

/// Persists daily tasks as `<appDocsDir>/tasks/YYYY-MM-DD.json`.
class LocalTaskStorage {
  LocalTaskStorage({
    Directory? baseDirectory,
    LogicalDateService? logicalDateService,
  }) : _baseDirectoryOverride = baseDirectory,
       _logicalDateService = logicalDateService ?? LogicalDateService();

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final Directory? _baseDirectoryOverride;
  final LogicalDateService _logicalDateService;
  Directory? _cachedTasksDir;

  Future<Directory> _tasksDirectory() async {
    final cached = _cachedTasksDir;
    if (cached != null && await cached.exists()) {
      return cached;
    }

    final baseDir =
        _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
    final tasksDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}tasks',
    );
    if (!await tasksDir.exists()) {
      await tasksDir.create(recursive: true);
    }
    _cachedTasksDir = tasksDir;
    return tasksDir;
  }

  Future<File> _fileForDate(String dateKey) async {
    final dir = await _tasksDirectory();
    return File('${dir.path}${Platform.pathSeparator}$dateKey.json');
  }

  /// Loads all tasks stored in `tasks/<dateKey>.json`.
  Future<List<TaskItem>> loadTasksForDate(String dateKey) async {
    final file = await _fileForDate(dateKey);
    if (!await file.exists()) {
      return <TaskItem>[];
    }
    return _readTaskFile(file, fallbackDateKey: dateKey);
  }

  /// Writes tasks for [dateKey] atomically with a UTC `updatedAt` envelope.
  Future<void> saveTasksForDate(String dateKey, List<TaskItem> tasks) async {
    final file = await _fileForDate(dateKey);
    final payload = <String, dynamic>{
      'date': dateKey,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'tasks': tasks.map((task) => task.toJson()).toList(),
    };
    final encoded = _prettyEncoder.convert(payload);
    await _writeSafely(file, encoded);
  }

  /// Queries all uncompleted, non-dropped tasks from files strictly earlier
  /// than [activeDateKey] (`date < activeLogicalDate`).
  Future<List<TaskItem>> loadPastUnfinishedTasks(String activeDateKey) async {
    final byDate = await loadAllTasksByDate();
    final sortedKeys = byDate.keys
        .where((key) => key.compareTo(activeDateKey) < 0)
        .toList()
      ..sort();

    final unfinished = <TaskItem>[];
    for (final key in sortedKeys) {
      for (final task in byDate[key]!) {
        final effectiveDate = task.date.isEmpty ? key : task.date;
        if (effectiveDate.compareTo(activeDateKey) < 0 &&
            !task.completed &&
            !task.dropped) {
          unfinished.add(
            task.date.isEmpty ? task.copyWith(date: effectiveDate) : task,
          );
        }
      }
    }
    return unfinished;
  }

  /// Loads every valid `tasks/YYYY-MM-DD.json` file mapped by date key.
  Future<Map<String, List<TaskItem>>> loadAllTasksByDate() async {
    final dir = await _tasksDirectory();
    final entities = await dir.list(followLinks: false).toList();
    final dateFiles = <({String key, File file})>[];

    for (final entity in entities) {
      if (entity is! File) continue;
      final fileName = entity.uri.pathSegments.isEmpty
          ? entity.path.split(Platform.pathSeparator).last
          : entity.uri.pathSegments.last;
      if (!fileName.endsWith('.json')) continue;
      final key = fileName.substring(0, fileName.length - 5);
      if (!_logicalDateService.isValidKey(key)) continue;
      dateFiles.add((key: key, file: entity));
    }

    dateFiles.sort((a, b) => a.key.compareTo(b.key));

    final result = <String, List<TaskItem>>{};
    for (final entry in dateFiles) {
      final tasks = await _readTaskFile(entry.file, fallbackDateKey: entry.key);
      if (tasks.isNotEmpty) {
        result[entry.key] = tasks;
      }
    }
    return result;
  }

  /// Flattens all stored tasks across all dates (for Global Search).
  Future<List<TaskItem>> loadAllTasks() async {
    final byDate = await loadAllTasksByDate();
    final all = <TaskItem>[];
    for (final tasks in byDate.values) {
      all.addAll(tasks);
    }
    return all;
  }

  /// Computes indicator summaries for every date that contains at least one
  /// non-dropped task.
  Future<Map<String, DateTaskSummary>> loadDateSummaries() async {
    final byDate = await loadAllTasksByDate();
    final summaries = <String, DateTaskSummary>{};

    for (final entry in byDate.entries) {
      final visible = entry.value.where((t) => !t.dropped).toList();
      if (visible.isEmpty) continue;
      summaries[entry.key] = DateTaskSummary(
        dateKey: entry.key,
        totalCount: visible.length,
        activeCount: visible.where((t) => !t.completed).length,
        hasDeadline: visible.any((t) => t.isDeadline && !t.completed),
      );
    }
    return summaries;
  }

  Future<List<TaskItem>> _readTaskFile(
    File file, {
    required String fallbackDateKey,
  }) async {
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return <TaskItem>[];
    }

    final decoded = jsonDecode(raw);
    final List<dynamic> rawTasks;
    if (decoded is Map<String, dynamic>) {
      final list = decoded['tasks'];
      rawTasks = list is List<dynamic> ? list : const <dynamic>[];
    } else if (decoded is List<dynamic>) {
      rawTasks = decoded;
    } else {
      return <TaskItem>[];
    }

    final tasks = <TaskItem>[];
    for (final item in rawTasks) {
      if (item is Map<String, dynamic>) {
        final parsed = TaskItem.fromJson(item);
        if (parsed.id.isEmpty) continue;
        tasks.add(
          parsed.date.isEmpty ? parsed.copyWith(date: fallbackDateKey) : parsed,
        );
      }
    }
    return tasks;
  }

  Future<void> _writeSafely(File target, String contents) async {
    final tempFile = File('${target.path}.tmp');
    await tempFile.writeAsString(contents, flush: true);
    try {
      await tempFile.rename(target.path);
    } on FileSystemException {
      await target.writeAsString(contents, flush: true);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }
}
