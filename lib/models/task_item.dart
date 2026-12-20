import 'package:flutter/foundation.dart';

/// Immutable task entry persisted inside `tasks/YYYY-MM-DD.json`.
@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    this.description = '',
    required this.date,
    this.completed = false,
    this.dropped = false,
    this.isDeadline = false,
    this.deadlineTime,
    this.reminderTime,
    this.recurringRuleId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;

  /// Logical date key formatted as `YYYY-MM-DD` (4:00 AM rollover).
  final String date;
  final bool completed;

  /// Marks an overdue task as intentionally dismissed while preserving history.
  final bool dropped;

  /// Marks a task as a deadline for distinct Calendar dot display and alerts.
  final bool isDeadline;

  /// Optional local time string (`HH:mm`) when [isDeadline] is enabled.
  final String? deadlineTime;

  /// Optional local reminder time (`HH:mm`) scheduled via local notifications.
  final String? reminderTime;

  /// Optional link to a [RecurringRule.id] when auto-populated by recurrence.
  final String? recurringRuleId;

  final DateTime createdAt;

  /// UTC timestamp prepared for Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  TaskItem copyWith({
    String? id,
    String? title,
    String? description,
    String? date,
    bool? completed,
    bool? dropped,
    bool? isDeadline,
    Object? deadlineTime = _sentinel,
    Object? reminderTime = _sentinel,
    Object? recurringRuleId = _sentinel,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      date: date ?? this.date,
      completed: completed ?? this.completed,
      dropped: dropped ?? this.dropped,
      isDeadline: isDeadline ?? this.isDeadline,
      deadlineTime: identical(deadlineTime, _sentinel)
          ? this.deadlineTime
          : deadlineTime as String?,
      reminderTime: identical(reminderTime, _sentinel)
          ? this.reminderTime
          : reminderTime as String?,
      recurringRuleId: identical(recurringRuleId, _sentinel)
          ? this.recurringRuleId
          : recurringRuleId as String?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'date': date,
      'completed': completed,
      'dropped': dropped,
      'isDeadline': isDeadline,
      if (deadlineTime != null && deadlineTime!.isNotEmpty)
        'deadlineTime': deadlineTime,
      if (reminderTime != null && reminderTime!.isNotEmpty)
        'reminderTime': reminderTime,
      if (recurringRuleId != null && recurringRuleId!.isNotEmpty)
        'recurringRuleId': recurringRuleId,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  /// Parses a task map while safely ignoring any unknown future schema fields.
  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final createdAt = _parseDateTime(json['createdAt']) ?? fallbackNow;
    final updatedAt = _parseDateTime(json['updatedAt']) ?? createdAt;
    final rawDeadlineTime = json['deadlineTime'];
    final rawReminderTime = json['reminderTime'];
    final rawRuleId = json['recurringRuleId'];
    return TaskItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      completed: (json['completed'] as bool?) ?? false,
      dropped: (json['dropped'] as bool?) ?? false,
      isDeadline: (json['isDeadline'] as bool?) ?? false,
      deadlineTime: rawDeadlineTime is String && rawDeadlineTime.isNotEmpty
          ? rawDeadlineTime
          : null,
      reminderTime: rawReminderTime is String && rawReminderTime.isNotEmpty
          ? rawReminderTime
          : null,
      recurringRuleId: rawRuleId is String && rawRuleId.isNotEmpty
          ? rawRuleId
          : null,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }

  static DateTime? _parseDateTime(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TaskItem &&
        other.id == id &&
        other.title == title &&
        other.description == description &&
        other.date == date &&
        other.completed == completed &&
        other.dropped == dropped &&
        other.isDeadline == isDeadline &&
        other.deadlineTime == deadlineTime &&
        other.reminderTime == reminderTime &&
        other.recurringRuleId == recurringRuleId &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    description,
    date,
    completed,
    dropped,
    isDeadline,
    deadlineTime,
    reminderTime,
    recurringRuleId,
    createdAt,
    updatedAt,
  );
}

const Object _sentinel = Object();
