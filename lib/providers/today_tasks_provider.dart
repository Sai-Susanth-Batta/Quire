import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/recurring_rule.dart';
import '../models/task_item.dart';
import '../services/local_task_storage.dart';
import '../services/logical_date_service.dart';

/// State controller for the Today screen, 4:00 AM logical day rollover,
/// recurring task auto-population, and Past Unfinished Tasks management.
class TodayTasksProvider extends ChangeNotifier {
  TodayTasksProvider({
    LocalTaskStorage? storage,
    LogicalDateService? logicalDateService,
    Uuid? uuid,
    this._enableRolloverTimer = true,
    this.onTasksChanged,
    this.onExcludeRecurringDate,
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

  /// Fired whenever task files change so Calendar stays synchronized.
  VoidCallback? onTasksChanged;

  /// Fired when a recurring task instance on Today is explicitly removed so
  /// it does not re-populate on the next restart.
  Future<void> Function(String ruleId, String dateKey)? onExcludeRecurringDate;

  Timer? _rolloverTimer;
  bool _disposed = false;
  bool _isLoading = true;
  bool _initialized = false;
  bool _materializing = false;
  String? _errorMessage;
  late String _activeDateKey;
  List<TaskItem> _todayTasks = const <TaskItem>[];
  List<TaskItem> _pastUnfinishedTasks = const <TaskItem>[];
  List<RecurringRule> _latestRules = const <RecurringRule>[];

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

  Future<void> initialize({List<RecurringRule>? initialRules}) async {
    if (initialRules != null) {
      _latestRules = List<RecurringRule>.of(initialRules);
    }
    _activeDateKey = _logicalDateService.activeLogicalDateKey();
    await _loadAllForActiveDate();
    _initialized = true;
    await _materializeMatchingRules();
    _scheduleNextRollover();
  }

  /// Accepts updated recurring rules and idempotently populates any matching
  /// rules for the active logical date without creating duplicates.
  Future<void> syncRecurringRules(List<RecurringRule> rules) async {
    _latestRules = List<RecurringRule>.of(rules);
    if (!_initialized || _isLoading) return;
    await _materializeMatchingRules();
  }

  /// Refreshes Today if the system clock crossed a 4:00 AM logical boundary.
  Future<void> checkLogicalDayRollover() async {
    final currentKey = _logicalDateService.activeLogicalDateKey();
    if (currentKey != _activeDateKey) {
      _activeDateKey = currentKey;
      await _loadAllForActiveDate();
      await _materializeMatchingRules();
    }
    _scheduleNextRollover();
  }

  Future<void> refresh() async {
    await _loadAllForActiveDate();
    await _materializeMatchingRules();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  Future<TaskItem?> addTask(
    String rawTitle, {
    String description = '',
    bool isDeadline = false,
    String? deadlineTime,
    String? reminderTime,
    String? recurringRuleId,
  }) async {
    final title = rawTitle.trim();
    if (title.isEmpty) return null;

    final nowUtc = _logicalDateService.now().toUtc();
    final task = TaskItem(
      id: _uuid.v4(),
      title: title,
      description: description.trim(),
      date: _activeDateKey,
      isDeadline: isDeadline,
      deadlineTime: isDeadline ? deadlineTime : null,
      reminderTime: reminderTime,
      recurringRuleId: recurringRuleId,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    final updated = <TaskItem>[..._todayTasks, task];
    final saved = await _persistTodayTasks(updated);
    return saved ? task : null;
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

  /// Updates title, description, deadline metadata, or recurring rule link
  /// for either a Today task or a past unfinished task.
  Future<void> updateTask(
    TaskItem original, {
    required String title,
    required String description,
    bool? isDeadline,
    Object? deadlineTime = _keepField,
    Object? reminderTime = _keepField,
    Object? recurringRuleId = _keepField,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) return;

    final nextIsDeadline = isDeadline ?? original.isDeadline;
    final nextDeadlineTime = identical(deadlineTime, _keepField)
        ? (nextIsDeadline ? original.deadlineTime : null)
        : (nextIsDeadline ? deadlineTime as String? : null);
    final nextReminderTime = identical(reminderTime, _keepField)
        ? original.reminderTime
        : reminderTime as String?;
    final nextRuleId = identical(recurringRuleId, _keepField)
        ? original.recurringRuleId
        : recurringRuleId as String?;

    final nowUtc = _logicalDateService.now().toUtc();
    final updatedTask = original.copyWith(
      title: trimmedTitle,
      description: description.trim(),
      isDeadline: nextIsDeadline,
      deadlineTime: nextDeadlineTime,
      reminderTime: nextReminderTime,
      recurringRuleId: nextRuleId,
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
        onTasksChanged?.call();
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

    final removed = _todayTasks[index];
    final updated = List<TaskItem>.of(_todayTasks)..removeAt(index);
    final saved = await _persistTodayTasks(updated);
    if (saved && removed.recurringRuleId != null) {
      await onExcludeRecurringDate?.call(
        removed.recurringRuleId!,
        _activeDateKey,
      );
    }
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
      onTasksChanged?.call();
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
      onTasksChanged?.call();
    } on Object catch (error) {
      _errorMessage = 'Could not drop task: $error';
      _notifySafely();
    }
  }

  Future<void> _materializeMatchingRules() async {
    if (_materializing || _disposed || _latestRules.isEmpty) return;
    _materializing = true;
    try {
      final activeDate = _logicalDateService.parseKey(_activeDateKey);
      final existingRuleIds = _todayTasks
          .map((t) => t.recurringRuleId)
          .whereType<String>()
          .toSet();

      final additions = <TaskItem>[];
      final nowUtc = _logicalDateService.now().toUtc();

      for (final rule in _latestRules) {
        if (!rule.matchesDate(activeDate, _activeDateKey)) continue;
        if (existingRuleIds.contains(rule.id)) continue;

        additions.add(
          TaskItem(
            id: _uuid.v4(),
            title: rule.title,
            description: rule.description,
            date: _activeDateKey,
            recurringRuleId: rule.id,
            createdAt: nowUtc,
            updatedAt: nowUtc,
          ),
        );
        existingRuleIds.add(rule.id);
      }

      if (additions.isNotEmpty) {
        await _persistTodayTasks(<TaskItem>[..._todayTasks, ...additions]);
      }
    } finally {
      _materializing = false;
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

  Future<bool> _persistTodayTasks(List<TaskItem> updated) async {
    try {
      await _storage.saveTasksForDate(_activeDateKey, updated);
      _todayTasks = updated;
      _errorMessage = null;
      _notifySafely();
      onTasksChanged?.call();
      return true;
    } on Object catch (error) {
      _errorMessage = 'Could not save tasks: $error';
      _notifySafely();
      return false;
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

const Object _keepField = Object();
