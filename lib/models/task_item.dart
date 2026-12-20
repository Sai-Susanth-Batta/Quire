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
  final DateTime createdAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  TaskItem copyWith({
    String? id,
    String? title,
    String? description,
    String? date,
    bool? completed,
    bool? dropped,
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
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  /// Parses a task map while safely ignoring any unknown future schema fields.
  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final createdAt = _parseDateTime(json['createdAt']) ?? fallbackNow;
    final updatedAt = _parseDateTime(json['updatedAt']) ?? createdAt;
    return TaskItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      completed: (json['completed'] as bool?) ?? false,
      dropped: (json['dropped'] as bool?) ?? false,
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
    createdAt,
    updatedAt,
  );
}
