import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/task_item.dart';
import '../services/local_task_storage.dart';
import '../services/logical_date_service.dart';

/// State controller for the Today screen, 4:00 AM logical day rollover,
/// and Past Unfinished Tasks management.
class TodayTasksProvider extends ChangeNotifier {
  TodayTasksProvider({
    LocalTaskStorage? storage,
    LogicalDateService? logicalDateService,
    Uuid? uuid,
    this._enableRolloverTimer = true,
  }) : _logicalDateService = logicalDateService ?? LogicalDateService(),
       _storage =
           storage ??
           LocalTaskStorage(logicalDateService: logicalDateService),
       _uuid = uuid ?? const Uuid() {
    _activeDateKey = _logicalDateService.activeLogicalDateKey();
  }

  final LocalTaskStorage _storage;
  final LogicalDateService _logicalDateService;
  final Uuid _uuid;
  final bool _enableRolloverTimer;

  Timer? _rolloverTimer;
  bool _disposed = false;
  bool _isLoading = true;
  bool _initialized = false;
  String? _errorMessage;
  late String _activeDateKey;
  List<TaskItem> _todayTasks = const <TaskItem>[];
  List<TaskItem> _pastUnfinishedTasks = const <TaskItem>[];

  String get activeDateKey => _activeDateKey;
  DateTime get activeLogicalDate =>
      _logicalDateService.parseKey(_activeDateKey);
  LogicalDateService get dateService => _logicalDateService;
  List<TaskItem> get todayTasks => List.unmodifiable(_todayTasks);
  List<TaskItem> get pastUnfinishedTasks =>
      List.unmodifiable(_pastUnfinishedTasks);
  bool get isLoading => _isLoading;
  bool get isInitialized => _initialized;
  String? get errorMessage => _errorMessage;
  bool get isBeforeResetWindow => _logicalDateService.isBeforeResetWindow();

  int get completedCount =>
      _todayTasks.where((task) => task.completed).length;
  int get remainingCount =>
      _todayTasks.where((task) => !task.completed).length;

  Future<void> initialize() async {
    _activeDateKey = _logicalDateService.activeLogicalDateKey();
    await _loadAllForActiveDate();
    _initialized = true;
    _scheduleNextRollover();
  }

  /// Refreshes Today if the system clock crossed a 4:00 AM logical boundary.
  Future<void> checkLogicalDayRollover() async {
    final currentKey = _logicalDateService.activeLogicalDateKey();
    if (currentKey != _activeDateKey) {
      _activeDateKey = currentKey;
      await _loadAllForActiveDate();
    }
    _scheduleNextRollover();
  }

  Future<void> refresh() => _loadAllForActiveDate();

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  Future<void> addTask(String rawTitle, {String description = ''}) async {
    final title = rawTitle.trim();
    if (title.isEmpty) return;

    final nowUtc = _logicalDateService.now().toUtc();
    final task = TaskItem(
      id: _uuid.v4(),
      title: title,
      description: description.trim(),
      date: _activeDateKey,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    final updated = <TaskItem>[..._todayTasks, task];
    await _persistTodayTasks(updated);
  }

  Future<void> toggleTaskCompleted(String taskId) async {
    final index = _todayTasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    final nowUtc = _logicalDateService.now().toUtc();
    final updated = List<TaskItem>.of(_todayTasks);
    updated[index] = updated[index].copyWith(
      completed: !updated[index].completed,
      updatedAt: nowUtc,
    );
    await _persistTodayTasks(updated);
  }

  /// Updates title/description for either a Today task or a past unfinished task.
  Future<void> updateTask(
    TaskItem original, {
    required String title,
    required String description,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) return;

    final trimmedDescription = description.trim();
    final nowUtc = _logicalDateService.now().toUtc();
    final updatedTask = original.copyWith(
      title: trimmedTitle,
      description: trimmedDescription,
      updatedAt: nowUtc,
    );

    try {
      if (original.date == _activeDateKey) {
        final index = _todayTasks.indexWhere((task) => task.id == original.id);
        if (index == -1) return;
        final next = List<TaskItem>.of(_todayTasks);
        next[index] = updatedTask;
        await _persistTodayTasks(next);
        return;
      }

      final originTasks = await _storage.loadTasksForDate(original.date);
      final originIndex = originTasks.indexWhere(
        (task) => task.id == original.id,
      );
      if (originIndex == -1) return;
      final nextOrigin = List<TaskItem>.of(originTasks);
      nextOrigin[originIndex] = updatedTask;
      await _storage.saveTasksForDate(original.date, nextOrigin);

      final pastIndex = _pastUnfinishedTasks.indexWhere(
        (task) => task.id == original.id,
      );
      if (pastIndex != -1) {
        final nextPast = List<TaskItem>.of(_pastUnfinishedTasks);
        nextPast[pastIndex] = updatedTask;
        _pastUnfinishedTasks = nextPast;
        _errorMessage = null;
        _notifySafely();
      }
    } on Object catch (error) {
      _errorMessage = 'Could not save task changes: $error';
      _notifySafely();
    }
  }

  /// Removes a task created on the active Today date (for typo cleanup).
  /// Past tasks are never deleted; they use [dropTask] instead.
  Future<void> removeTodayTask(String taskId) async {
    final index = _todayTasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    final updated = List<TaskItem>.of(_todayTasks)..removeAt(index);
    await _persistTodayTasks(updated);
  }

  /// Moves a past unfinished task into Today's task file.
  Future<void> moveToToday(TaskItem task) {
    return rescheduleTask(task, _logicalDateService.parseKey(_activeDateKey));
  }

  /// Reschedules [task] to [pickedDate], updating both the origin and target
  /// date JSON files without losing existing tasks on either date.
  Future<void> rescheduleTask(TaskItem task, DateTime pickedDate) async {
    final targetKey = _logicalDateService.formatKey(pickedDate);
    if (targetKey == task.date) return;

    try {
      final nowUtc = _logicalDateService.now().toUtc();
      final originTasks = await _storage.loadTasksForDate(task.date);
      final remainingOrigin = originTasks
          .where((item) => item.id != task.id)
          .toList();
      await _storage.saveTasksForDate(task.date, remainingOrigin);

      final movedTask = task.copyWith(
        date: targetKey,
        dropped: false,
        updatedAt: nowUtc,
      );
      final targetTasks = targetKey == _activeDateKey
          ? List<TaskItem>.of(_todayTasks)
          : await _storage.loadTasksForDate(targetKey);
      if (!targetTasks.any((item) => item.id == movedTask.id)) {
        targetTasks.add(movedTask);
      }
      await _storage.saveTasksForDate(targetKey, targetTasks);

      _pastUnfinishedTasks = _pastUnfinishedTasks
          .where((item) => item.id != task.id)
          .toList();

      if (targetKey == _activeDateKey) {
        _todayTasks = targetTasks;
      } else if (targetKey.compareTo(_activeDateKey) < 0) {
        final nextPast = List<TaskItem>.of(_pastUnfinishedTasks)..add(movedTask);
        nextPast.sort((a, b) => a.date.compareTo(b.date));
        _pastUnfinishedTasks = nextPast;
      }

      _errorMessage = null;
      _notifySafely();
    } on Object catch (error) {
      _errorMessage = 'Could not reschedule task: $error';
      _notifySafely();
    }
  }

  /// Archives a past unfinished task in place with `dropped: true`.
  Future<void> dropTask(TaskItem task) async {
    try {
      final nowUtc = _logicalDateService.now().toUtc();
      final originTasks = await _storage.loadTasksForDate(task.date);
      final index = originTasks.indexWhere((item) => item.id == task.id);
      if (index != -1) {
        final nextOrigin = List<TaskItem>.of(originTasks);
        nextOrigin[index] = nextOrigin[index].copyWith(
          dropped: true,
          updatedAt: nowUtc,
        );
        await _storage.saveTasksForDate(task.date, nextOrigin);
      }

      _pastUnfinishedTasks = _pastUnfinishedTasks
          .where((item) => item.id != task.id)
          .toList();
      _errorMessage = null;
      _notifySafely();
    } on Object catch (error) {
      _errorMessage = 'Could not drop task: $error';
      _notifySafely();
    }
  }

  Future<void> _loadAllForActiveDate() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final results = await Future.wait<List<TaskItem>>([
        _storage.loadTasksForDate(_activeDateKey),
        _storage.loadPastUnfinishedTasks(_activeDateKey),
      ]);
      _todayTasks = results[0];
      _pastUnfinishedTasks = results[1];
    } on Object catch (error) {
      _errorMessage = 'Could not load tasks: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<void> _persistTodayTasks(List<TaskItem> updated) async {
    try {
      await _storage.saveTasksForDate(_activeDateKey, updated);
      _todayTasks = updated;
      _errorMessage = null;
      _notifySafely();
    } on Object catch (error) {
      _errorMessage = 'Could not save tasks: $error';
      _notifySafely();
    }
  }

  void _scheduleNextRollover() {
    _rolloverTimer?.cancel();
    if (!_enableRolloverTimer || _disposed) return;

    final delay = _logicalDateService.durationUntilNextRollover();
    _rolloverTimer = Timer(delay + const Duration(seconds: 1), () {
      checkLogicalDayRollover();
    });
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _rolloverTimer?.cancel();
    super.dispose();
  }
}
