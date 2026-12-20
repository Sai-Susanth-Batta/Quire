import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task_item.dart';
import 'logical_date_service.dart';

/// Cross-platform local notification scheduler for task reminders, deadline
/// alerts, and optional post-4:00 AM morning unfinished-task check-ins.
class NotificationService {
  NotificationService({LogicalDateService? logicalDateService})
    : _logicalDateService = logicalDateService ?? LogicalDateService();

  static const int _morningCheckInId = 900001;
  static const String _deadlineChannelId = 'quire_deadlines';
  static const String _morningChannelId = 'quire_morning';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final LogicalDateService _logicalDateService;

  bool _initialized = false;
  bool _supported = false;

  bool get isSupported => _supported;

  /// Initializes timezone database and notification plugin safely per platform.
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      tz_data.initializeTimeZones();
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } on Object {
      // Fallback silently to UTC if platform timezone lookup fails.
    }

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const windowsSettings = WindowsInitializationSettings(
        appName: 'Quire',
        appUserModelId: 'com.quire.workspace',
        guid: 'd4b9f27a-832c-41d5-9c12-406d1d0c9a21',
      );
      const settings = InitializationSettings(
        android: androidSettings,
        windows: windowsSettings,
      );

      if (Platform.isAndroid || Platform.isWindows) {
        await _plugin.initialize(settings: settings);
        _supported = true;
      }
    } on Object {
      // Keep app 100% functional even on platforms/tests where native
      // notification channels are unavailable.
      _supported = false;
    }
  }

  /// Requests Android 13+ `POST_NOTIFICATIONS` permission when applicable.
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    try {
      if (Platform.isAndroid) {
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await androidImpl?.requestNotificationsPermission();
        return granted ?? false;
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// Re-schedules all upcoming task/deadline notifications and the optional
  /// morning unfinished-task check-in.
  Future<void> syncAllReminders({
    required List<TaskItem> allTasks,
    required String activeLogicalDateKey,
    required int unfinishedPastCount,
    required bool morningReminderEnabled,
    required String morningReminderTime,
  }) async {
    if (!_supported) return;

    try {
      await _plugin.cancelAll();
    } on Object {
      return;
    }

    final now = DateTime.now();

    for (final task in allTasks) {
      if (task.completed || task.dropped) continue;
      if (!_logicalDateService.isValidKey(task.date)) continue;

      final taskDay = _logicalDateService.parseKey(task.date);

      // 1. Explicit per-task reminder time.
      final reminderTime = task.reminderTime;
      if (reminderTime != null && reminderTime.isNotEmpty) {
        final parsed = _combineDateAndTime(taskDay, reminderTime);
        if (parsed != null && parsed.isAfter(now)) {
          await _scheduleOne(
            id: _stableId('rem:${task.id}'),
            title: task.isDeadline ? 'Deadline reminder' : 'Task reminder',
            body: task.title,
            when: parsed,
            channelId: _deadlineChannelId,
            channelName: 'Deadlines & Task Reminders',
            channelDescription: 'Alerts for scheduled tasks and deadlines',
          );
        }
      }

      // 2. Default approaching deadline alerts (1 day prior 09:00 + due day 09:00).
      if (task.isDeadline && task.date.compareTo(activeLogicalDateKey) >= 0) {
        final dayBefore = DateTime(
          taskDay.year,
          taskDay.month,
          taskDay.day - 1,
          9,
          0,
        );
        if (dayBefore.isAfter(now)) {
          await _scheduleOne(
            id: _stableId('dl-prev:${task.id}'),
            title: 'Deadline tomorrow',
            body: task.deadlineTime != null
                ? '${task.title} (due ${task.deadlineTime})'
                : task.title,
            when: dayBefore,
            channelId: _deadlineChannelId,
            channelName: 'Deadlines & Task Reminders',
            channelDescription: 'Alerts for scheduled tasks and deadlines',
          );
        }

        final morningOf = DateTime(taskDay.year, taskDay.month, taskDay.day, 9);
        if (morningOf.isAfter(now)) {
          await _scheduleOne(
            id: _stableId('dl-day:${task.id}'),
            title: 'Deadline today',
            body: task.deadlineTime != null
                ? '${task.title} (due ${task.deadlineTime})'
                : task.title,
            when: morningOf,
            channelId: _deadlineChannelId,
            channelName: 'Deadlines & Task Reminders',
            channelDescription: 'Alerts for scheduled tasks and deadlines',
          );
        }
      }
    }

    // 3. Optional daily morning check-in ONLY when unfinished past tasks exist.
    if (morningReminderEnabled && unfinishedPastCount > 0) {
      final hm = _parseHourMinute(morningReminderTime) ?? (hour: 9, minute: 0);
      var nextMorning = DateTime(now.year, now.month, now.day, hm.hour, hm.minute);
      if (!nextMorning.isAfter(now)) {
        nextMorning = nextMorning.add(const Duration(days: 1));
      }
      final label = unfinishedPastCount == 1
          ? '1 unfinished task is waiting from earlier.'
          : '$unfinishedPastCount unfinished tasks are waiting from earlier.';
      await _scheduleOne(
        id: _morningCheckInId,
        title: 'Quire morning check-in',
        body: label,
        when: nextMorning,
        channelId: _morningChannelId,
        channelName: 'Morning Check-in',
        channelDescription: 'Reminder for unfinished tasks from earlier days',
      );
    }
  }

  Future<void> _scheduleOne({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required String channelId,
    required String channelName,
    required String channelDescription,
  }) async {
    try {
      final scheduled = tz.TZDateTime.from(when, tz.local);
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        windows: const WindowsNotificationDetails(),
      );

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on Object {
      // Fall back gracefully if a desktop platform cannot schedule toast times.
    }
  }

  DateTime? _combineDateAndTime(DateTime date, String rawTime) {
    final hm = _parseHourMinute(rawTime);
    if (hm == null) return null;
    return DateTime(date.year, date.month, date.day, hm.hour, hm.minute);
  }

  ({int hour, int minute})? _parseHourMinute(String rawTime) {
    final parts = rawTime.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return (hour: h, minute: m);
  }

  int _stableId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x3FFFFFFF;
    }
    return hash == _morningCheckInId ? hash + 1 : hash;
  }
}
