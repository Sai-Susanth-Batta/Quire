import 'package:flutter/foundation.dart';

import '../services/local_preferences_service.dart';
import '../services/local_task_storage.dart';
import '../services/logical_date_service.dart';
import '../services/notification_service.dart';

/// State controller for local reminder preferences and notification rescheduling.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({
    NotificationService? notificationService,
    LocalPreferencesService? preferencesService,
    LocalTaskStorage? taskStorage,
    LogicalDateService? logicalDateService,
  }) : _notificationService = notificationService ?? NotificationService(),
       _prefsService = preferencesService ?? LocalPreferencesService(),
       _taskStorage = taskStorage ?? LocalTaskStorage(),
       _logicalDateService = logicalDateService ?? LogicalDateService();

  final NotificationService _notificationService;
  final LocalPreferencesService _prefsService;
  final LocalTaskStorage _taskStorage;
  final LogicalDateService _logicalDateService;

  bool _disposed = false;
  bool _morningReminderEnabled = true;
  String _morningReminderTime = '09:00';
  bool _permissionGranted = false;

  bool get morningReminderEnabled => _morningReminderEnabled;
  String get morningReminderTime => _morningReminderTime;
  bool get isSupported => _notificationService.isSupported;
  bool get permissionGranted => _permissionGranted;

  Future<void> initialize() async {
    final prefs = await _prefsService.loadPreferences();
    _morningReminderEnabled = prefs.morningReminderEnabled;
    _morningReminderTime = prefs.morningReminderTime;
    await _notificationService.initialize();
    _notifySafely();
    await rescheduleAll();
  }

  Future<bool> requestPermission() async {
    final granted = await _notificationService.requestPermission();
    _permissionGranted = granted;
    _notifySafely();
    if (granted) {
      await rescheduleAll();
    }
    return granted;
  }

  Future<void> setMorningReminderEnabled(bool enabled) async {
    _morningReminderEnabled = enabled;
    _notifySafely();
    final prefs = await _prefsService.loadPreferences();
    await _prefsService.savePreferences(
      prefs.copyWith(morningReminderEnabled: enabled),
    );
    await rescheduleAll();
  }

  Future<void> setMorningReminderTime(String hhMm) async {
    _morningReminderTime = hhMm;
    _notifySafely();
    final prefs = await _prefsService.loadPreferences();
    await _prefsService.savePreferences(
      prefs.copyWith(morningReminderTime: hhMm),
    );
    await rescheduleAll();
  }

  Future<void> rescheduleAll() async {
    try {
      final activeKey = _logicalDateService.activeLogicalDateKey();
      final allTasks = await _taskStorage.loadAllTasks();
      final pastUnfinishedCount = allTasks
          .where(
            (task) =>
                task.date.compareTo(activeKey) < 0 &&
                !task.completed &&
                !task.dropped,
          )
          .length;

      await _notificationService.syncAllReminders(
        allTasks: allTasks,
        activeLogicalDateKey: activeKey,
        unfinishedPastCount: pastUnfinishedCount,
        morningReminderEnabled: _morningReminderEnabled,
        morningReminderTime: _morningReminderTime,
      );
    } on Object {
      // Never block user flows if scheduling encounters a platform limitation.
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
