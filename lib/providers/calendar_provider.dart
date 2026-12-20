import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/task_item.dart';
import '../services/local_task_storage.dart';
import '../services/logical_date_service.dart';

/// Display mode for the Calendar grid.
enum CalendarViewMode { month, week }

/// State controller for the Calendar screen: month/week grid, indicator dots,
/// past/future date browsing, and direct scheduling of tasks and deadlines.
class CalendarProvider extends ChangeNotifier {
  CalendarProvider({
    LocalTaskStorage? storage,
    LogicalDateService? logicalDateService,
    Uuid? uuid,
    this.onTasksChanged,
  }) : _logicalDateService = logicalDateService ?? LogicalDateService(),
       _storage =
           storage ??
           LocalTaskStorage(logicalDateService: logicalDateService),
       _uuid = uuid ?? const Uuid() {
    final todayKey = _logicalDateService.activeLogicalDateKey();
    _selectedDateKey = todayKey;
    _focusedDate = _logicalDateService.parseKey(todayKey);
  }

  final LocalTaskStorage _storage;
  final LogicalDateService _logicalDateService;
  final Uuid _uuid;

  /// Fired whenever Calendar mutates a task file so Today stays synchronized.
  VoidCallback? onTasksChanged;

  bool _disposed = false;
  bool _isLoading = true;
  String? _errorMessage;
  CalendarViewMode _viewMode = CalendarViewMode.month;
  late DateTime _focusedDate;
  late String _selectedDateKey;
  Map<String, DateTaskSummary> _summaries = const <String, DateTaskSummary>{};
  List<TaskItem> _selectedDateTasks = const <TaskItem>[];

  LogicalDateService get dateService => _logicalDateService;
  CalendarViewMode get viewMode => _viewMode;
  DateTime get focusedDate => _focusedDate;
  String get selectedDateKey => _selectedDateKey;
  DateTime get selectedDate => _logicalDateService.parseKey(_selectedDateKey);
  String get activeLogicalDateKey => _logicalDateService.activeLogicalDateKey();
  Map<String, DateTaskSummary> get summaries => _summaries;
  List<TaskItem> get selectedDateTasks => List.unmodifiable(_selectedDateTasks);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() => refresh();

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final results = await Future.wait<Object>([
        _storage.loadDateSummaries(),
        _storage.loadTasksForDate(_selectedDateKey),
      ]);
      _summaries = results[0] as Map<String, DateTaskSummary>;
      _selectedDateTasks = results[1] as List<TaskItem>;
    } on Object catch (error) {
      _errorMessage = 'Could not load calendar tasks: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  void setViewMode(CalendarViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    _notifySafely();
  }

  void goPrevious() {
    if (_viewMode == CalendarViewMode.month) {
      _focusedDate = DateTime(_focusedDate.year, _focusedDate.month - 1, 1);
    } else {
      _focusedDate = _focusedDate.subtract(const Duration(days: 7));
    }
    _notifySafely();
  }

  void goNext() {
    if (_viewMode == CalendarViewMode.month) {
      _focusedDate = DateTime(_focusedDate.year, _focusedDate.month + 1, 1);
    } else {
      _focusedDate = _focusedDate.add(const Duration(days: 7));
    }
    _notifySafely();
  }

  Future<void> jumpToToday() {
    return selectDate(activeLogicalDateKey);
  }

  Future<void> selectDate(String dateKey) async {
    final parsed = _logicalDateService.parseKey(dateKey);
    _selectedDateKey = dateKey;
    _focusedDate = parsed;
    _notifySafely();

    try {
      _selectedDateTasks = await _storage.loadTasksForDate(dateKey);
      _errorMessage = null;
      _notifySafely();
    } on Object catch (error) {
      _errorMessage = 'Could not load tasks for $dateKey: $error';
      _notifySafely();
    }
  }

  Future<TaskItem?> addTaskForSelectedDate(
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
      date: _selectedDateKey,
      isDeadline: isDeadline,
      deadlineTime: isDeadline ? deadlineTime : null,
      reminderTime: reminderTime,
      recurringRuleId: recurringRuleId,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    final next = <TaskItem>[..._selectedDateTasks, task];
    final saved = await _persistSelectedDate(next);
    return saved ? task : null;
  }

  Future<void> toggleTaskCompleted(TaskItem task) async {
    final index = _selectedDateTasks.indexWhere((t) => t.id == task.id);
    if (index == -1) return;

    final next = List<TaskItem>.of(_selectedDateTasks);
    next[index] = next[index].copyWith(
      completed: !next[index].completed,
      updatedAt: _logicalDateService.now().toUtc(),
    );
    await _persistSelectedDate(next);
  }

  Future<void> updateTask(
    TaskItem original, {
    required String title,
    required String description,
    required bool isDeadline,
    String? deadlineTime,
    Object? reminderTime = _keepRule,
    Object? recurringRuleId = _keepRule,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final index = _selectedDateTasks.indexWhere((t) => t.id == original.id);
    if (index == -1) return;

    final next = List<TaskItem>.of(_selectedDateTasks);
    next[index] = original.copyWith(
      title: trimmed,
      description: description.trim(),
      isDeadline: isDeadline,
      deadlineTime: isDeadline ? deadlineTime : null,
      reminderTime: identical(reminderTime, _keepRule)
          ? original.reminderTime
          : reminderTime as String?,
      recurringRuleId: identical(recurringRuleId, _keepRule)
          ? original.recurringRuleId
          : recurringRuleId as String?,
      updatedAt: _logicalDateService.now().toUtc(),
    );
    await _persistSelectedDate(next);
  }

  /// Drops a past task in place (never deleting past task history).
  Future<void> dropTask(TaskItem task) async {
    final index = _selectedDateTasks.indexWhere((t) => t.id == task.id);
    if (index == -1) return;

    final next = List<TaskItem>.of(_selectedDateTasks);
    next[index] = next[index].copyWith(
      dropped: true,
      updatedAt: _logicalDateService.now().toUtc(),
    );
    await _persistSelectedDate(next);
  }

  /// Removes a task strictly on today or future dates (`date >= activeDate`).
  Future<void> removeUpcomingOrTodayTask(TaskItem task) async {
    if (task.date.compareTo(activeLogicalDateKey) < 0) return;
    final next = _selectedDateTasks.where((t) => t.id != task.id).toList();
    if (next.length == _selectedDateTasks.length) return;
    await _persistSelectedDate(next);
  }

  Future<bool> _persistSelectedDate(List<TaskItem> next) async {
    try {
      await _storage.saveTasksForDate(_selectedDateKey, next);
      _selectedDateTasks = next;
      _summaries = await _storage.loadDateSummaries();
      _errorMessage = null;
      _notifySafely();
      onTasksChanged?.call();
      return true;
    } on Object catch (error) {
      _errorMessage = 'Could not save calendar tasks: $error';
      _notifySafely();
      return false;
    }
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

const Object _keepRule = Object();
