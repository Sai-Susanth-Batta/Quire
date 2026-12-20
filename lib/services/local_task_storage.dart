import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/task_item.dart';
import 'logical_date_service.dart';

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
      if (key.compareTo(activeDateKey) < 0) {
        dateFiles.add((key: key, file: entity));
      }
    }

    dateFiles.sort((a, b) => a.key.compareTo(b.key));

    final unfinished = <TaskItem>[];
    for (final entry in dateFiles) {
      final tasks = await _readTaskFile(entry.file, fallbackDateKey: entry.key);
      for (final task in tasks) {
        final effectiveDate = task.date.isEmpty ? entry.key : task.date;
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
      // On some Windows filesystems rename may fail when replacing an existing
      // file; fall back to a direct write and clean up the temporary file.
      await target.writeAsString(contents, flush: true);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }
}
