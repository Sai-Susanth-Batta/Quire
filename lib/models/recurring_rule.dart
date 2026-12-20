import 'package:flutter/foundation.dart';

/// Supported recurrence frequencies in Phase 2.
enum RecurrenceFrequency {
  daily,
  weekly;

  static RecurrenceFrequency fromName(Object? raw) {
    if (raw == 'weekly') return RecurrenceFrequency.weekly;
    return RecurrenceFrequency.daily;
  }
}

/// Immutable recurring task rule persisted in `meta/recurring.json`.
@immutable
class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.title,
    this.description = '',
    required this.frequency,
    this.weekdays = const <int>[],
    required this.startDate,
    this.active = true,
    this.excludedDates = const <String>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final RecurrenceFrequency frequency;

  /// ISO weekday numbers (1 = Monday ... 7 = Sunday) used when [frequency]
  /// is [RecurrenceFrequency.weekly].
  final List<int> weekdays;

  /// First logical date (`YYYY-MM-DD`) on which this rule applies.
  final String startDate;

  final bool active;

  /// Logical dates (`YYYY-MM-DD`) where the user explicitly removed that day's
  /// generated task instance so it does not reappear on restart.
  final List<String> excludedDates;

  final DateTime createdAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  static const Map<int, String> _shortDayNames = <int, String>{
    DateTime.monday: 'Mon',
    DateTime.tuesday: 'Tue',
    DateTime.wednesday: 'Wed',
    DateTime.thursday: 'Thu',
    DateTime.friday: 'Fri',
    DateTime.saturday: 'Sat',
    DateTime.sunday: 'Sun',
  };

  static const Map<int, String> _fullDayNames = <int, String>{
    DateTime.monday: 'Monday',
    DateTime.tuesday: 'Tuesday',
    DateTime.wednesday: 'Wednesday',
    DateTime.thursday: 'Thursday',
    DateTime.friday: 'Friday',
    DateTime.saturday: 'Saturday',
    DateTime.sunday: 'Sunday',
  };

  /// Returns `true` if this rule should populate a task on [dateKey].
  bool matchesDate(DateTime date, String dateKey) {
    if (!active) return false;
    if (dateKey.compareTo(startDate) < 0) return false;
    if (excludedDates.contains(dateKey)) return false;
    return switch (frequency) {
      RecurrenceFrequency.daily => true,
      RecurrenceFrequency.weekly => weekdays.contains(date.weekday),
    };
  }

  /// Concise human-readable description such as `Every day` or `Every Wed`.
  String get humanLabel {
    if (frequency == RecurrenceFrequency.daily) {
      return 'Every day';
    }
    final sorted = _normalizeWeekdays(weekdays);
    if (sorted.isEmpty) return 'Weekly';
    if (sorted.length == 7) return 'Every day';
    if (listEquals(sorted, const <int>[1, 2, 3, 4, 5])) return 'Weekdays';
    if (listEquals(sorted, const <int>[6, 7])) return 'Weekends';
    if (sorted.length == 1) {
      return 'Every ${_fullDayNames[sorted.first]}';
    }
    return sorted.map((d) => _shortDayNames[d] ?? '').join(', ');
  }

  RecurringRule copyWith({
    String? id,
    String? title,
    String? description,
    RecurrenceFrequency? frequency,
    List<int>? weekdays,
    String? startDate,
    bool? active,
    List<String>? excludedDates,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RecurringRule(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays != null ? _normalizeWeekdays(weekdays) : this.weekdays,
      startDate: startDate ?? this.startDate,
      active: active ?? this.active,
      excludedDates: excludedDates ?? this.excludedDates,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'frequency': frequency.name,
      'weekdays': _normalizeWeekdays(weekdays),
      'startDate': startDate,
      'active': active,
      if (excludedDates.isNotEmpty) 'excludedDates': excludedDates,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory RecurringRule.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final createdAt = _parseDateTime(json['createdAt']) ?? fallbackNow;
    final updatedAt = _parseDateTime(json['updatedAt']) ?? createdAt;

    final rawDays = json['weekdays'];
    final weekdays = rawDays is List<dynamic>
        ? _normalizeWeekdays(rawDays.whereType<num>().map((n) => n.toInt()))
        : const <int>[];

    final rawExcluded = json['excludedDates'];
    final excluded = rawExcluded is List<dynamic>
        ? rawExcluded.whereType<String>().toSet().toList()
        : const <String>[];

    return RecurringRule(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      frequency: RecurrenceFrequency.fromName(json['frequency']),
      weekdays: weekdays,
      startDate: (json['startDate'] as String?) ?? '',
      active: (json['active'] as bool?) ?? true,
      excludedDates: excluded,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }

  static List<int> _normalizeWeekdays(Iterable<int> raw) {
    final unique = raw.where((day) => day >= 1 && day <= 7).toSet().toList()
      ..sort();
    return unique;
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
    return other is RecurringRule &&
        other.id == id &&
        other.title == title &&
        other.description == description &&
        other.frequency == frequency &&
        listEquals(other.weekdays, weekdays) &&
        other.startDate == startDate &&
        other.active == active &&
        listEquals(other.excludedDates, excludedDates) &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    description,
    frequency,
    Object.hashAll(weekdays),
    startDate,
    active,
    Object.hashAll(excludedDates),
    createdAt,
    updatedAt,
  );
}
