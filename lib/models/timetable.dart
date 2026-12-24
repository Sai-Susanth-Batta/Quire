import 'package:flutter/foundation.dart';

/// Classification for recurring weekly college timetable slots.
enum ClassSlotKind {
  lecture('Lecture'),
  lab('Lab'),
  tutorial('Tutorial'),
  seminar('Seminar');

  const ClassSlotKind(this.label);

  final String label;

  static ClassSlotKind fromRaw(Object? raw) {
    if (raw is String) {
      final lower = raw.toLowerCase();
      for (final kind in ClassSlotKind.values) {
        if (kind.name == lower || kind.label.toLowerCase() == lower) {
          return kind;
        }
      }
    }
    return ClassSlotKind.lecture;
  }
}

/// Time-range utilities for `HH:mm` 24-hour strings.
abstract final class TimetableTime {
  static final RegExp _pattern = RegExp(r'^(\d{1,2}):(\d{2})$');

  /// Converts `HH:mm` to minutes since midnight (`0..1439`). Returns `null` if invalid.
  static int? toMinutes(String raw) {
    final match = _pattern.firstMatch(raw.trim());
    if (match == null) return null;
    final h = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  /// Normalizes `H:m` into zero-padded `HH:mm`.
  static String normalize(String raw) {
    final mins = toMinutes(raw);
    if (mins == null) return raw.trim();
    final h = (mins ~/ 60).toString().padLeft(2, '0');
    final m = (mins % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  static String formatRange(String start, String end) => '$start – $end';

  static String fromDateTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Returns `true` when two `[start, end)` intervals strictly overlap.
  static bool overlaps(
    String startA,
    String endA,
    String startB,
    String endB,
  ) {
    final a1 = toMinutes(startA);
    final a2 = toMinutes(endA);
    final b1 = toMinutes(startB);
    final b2 = toMinutes(endB);
    if (a1 == null || a2 == null || b1 == null || b2 == null) return false;
    return a1 < b2 && b1 < a2;
  }
}

/// Recurring weekly class slot persisted inside `timetable.json`.
@immutable
class ClassSlot {
  const ClassSlot({
    required this.id,
    required this.subject,
    this.room = '',
    required this.weekday,
    required this.startTime,
    required this.endTime,
    this.kind = ClassSlotKind.lecture,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String subject;
  final String room;

  /// ISO weekday (`1` = Monday ... `7` = Sunday).
  final int weekday;
  final String startTime;
  final String endTime;
  final ClassSlotKind kind;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  ClassSlot copyWith({
    String? id,
    String? subject,
    String? room,
    int? weekday,
    String? startTime,
    String? endTime,
    ClassSlotKind? kind,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ClassSlot(
      id: id ?? this.id,
      subject: subject ?? this.subject,
      room: room ?? this.room,
      weekday: weekday ?? this.weekday,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      kind: kind ?? this.kind,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'subject': subject,
    'room': room,
    'weekday': weekday,
    'startTime': startTime,
    'endTime': endTime,
    'kind': kind.name,
    'notes': notes,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory ClassSlot.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final created = _parseDate(json['createdAt']) ?? now;
    final updated = _parseDate(json['updatedAt']) ?? created;
    final rawWeekday = (json['weekday'] as num?)?.toInt() ?? DateTime.monday;
    return ClassSlot(
      id: (json['id'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? 'Untitled Class',
      room: (json['room'] as String?) ?? '',
      weekday: rawWeekday.clamp(DateTime.monday, DateTime.sunday),
      startTime: TimetableTime.normalize(
        (json['startTime'] as String?) ?? '09:00',
      ),
      endTime: TimetableTime.normalize(
        (json['endTime'] as String?) ?? '10:00',
      ),
      kind: ClassSlotKind.fromRaw(json['kind']),
      notes: (json['notes'] as String?) ?? '',
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClassSlot &&
          other.id == id &&
          other.subject == subject &&
          other.room == room &&
          other.weekday == weekday &&
          other.startTime == startTime &&
          other.endTime == endTime &&
          other.kind == kind &&
          other.notes == notes &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt);

  @override
  int get hashCode => Object.hash(
    id,
    subject,
    room,
    weekday,
    startTime,
    endTime,
    kind,
    notes,
    createdAt,
    updatedAt,
  );
}

/// Time-boxed daily schedule block linked to an optional [TaskItem.id].
@immutable
class PersonalBlock {
  const PersonalBlock({
    required this.id,
    required this.date,
    required this.title,
    required this.startTime,
    required this.endTime,
    this.linkedTaskId,
    this.linkedTaskDate,
    this.replacesClassSlotId,
    this.replacesSubject,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;

  /// Logical date key (`YYYY-MM-DD`).
  final String date;
  final String title;
  final String startTime;
  final String endTime;

  /// Single source of truth link to a `TaskItem`.
  final String? linkedTaskId;
  final String? linkedTaskDate;

  /// Populated when this block replaces a cancelled class slot on [date].
  final String? replacesClassSlotId;
  final String? replacesSubject;

  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  PersonalBlock copyWith({
    String? id,
    String? date,
    String? title,
    String? startTime,
    String? endTime,
    Object? linkedTaskId = _sentinel,
    Object? linkedTaskDate = _sentinel,
    Object? replacesClassSlotId = _sentinel,
    Object? replacesSubject = _sentinel,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PersonalBlock(
      id: id ?? this.id,
      date: date ?? this.date,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      linkedTaskId: identical(linkedTaskId, _sentinel)
          ? this.linkedTaskId
          : linkedTaskId as String?,
      linkedTaskDate: identical(linkedTaskDate, _sentinel)
          ? this.linkedTaskDate
          : linkedTaskDate as String?,
      replacesClassSlotId: identical(replacesClassSlotId, _sentinel)
          ? this.replacesClassSlotId
          : replacesClassSlotId as String?,
      replacesSubject: identical(replacesSubject, _sentinel)
          ? this.replacesSubject
          : replacesSubject as String?,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'date': date,
    'title': title,
    'startTime': startTime,
    'endTime': endTime,
    if (linkedTaskId != null && linkedTaskId!.isNotEmpty)
      'linkedTaskId': linkedTaskId,
    if (linkedTaskDate != null && linkedTaskDate!.isNotEmpty)
      'linkedTaskDate': linkedTaskDate,
    if (replacesClassSlotId != null && replacesClassSlotId!.isNotEmpty)
      'replacesClassSlotId': replacesClassSlotId,
    if (replacesSubject != null && replacesSubject!.isNotEmpty)
      'replacesSubject': replacesSubject,
    'notes': notes,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory PersonalBlock.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final created = _parseDate(json['createdAt']) ?? now;
    final updated = _parseDate(json['updatedAt']) ?? created;
    final taskId = json['linkedTaskId'];
    final taskDate = json['linkedTaskDate'];
    final repId = json['replacesClassSlotId'];
    final repSub = json['replacesSubject'];
    return PersonalBlock(
      id: (json['id'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled Block',
      startTime: TimetableTime.normalize(
        (json['startTime'] as String?) ?? '10:00',
      ),
      endTime: TimetableTime.normalize(
        (json['endTime'] as String?) ?? '11:00',
      ),
      linkedTaskId: taskId is String && taskId.isNotEmpty ? taskId : null,
      linkedTaskDate: taskDate is String && taskDate.isNotEmpty
          ? taskDate
          : null,
      replacesClassSlotId: repId is String && repId.isNotEmpty ? repId : null,
      replacesSubject: repSub is String && repSub.isNotEmpty ? repSub : null,
      notes: (json['notes'] as String?) ?? '',
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PersonalBlock &&
          other.id == id &&
          other.date == date &&
          other.title == title &&
          other.startTime == startTime &&
          other.endTime == endTime &&
          other.linkedTaskId == linkedTaskId &&
          other.linkedTaskDate == linkedTaskDate &&
          other.replacesClassSlotId == replacesClassSlotId &&
          other.replacesSubject == replacesSubject &&
          other.notes == notes &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt);

  @override
  int get hashCode => Object.hash(
    id,
    date,
    title,
    startTime,
    endTime,
    linkedTaskId,
    linkedTaskDate,
    replacesClassSlotId,
    replacesSubject,
    notes,
    createdAt,
    updatedAt,
  );
}

/// Single-date override marking one recurring [ClassSlot] occurrence cancelled.
@immutable
class ClassOverride {
  const ClassOverride({
    required this.id,
    required this.date,
    required this.classSlotId,
    this.cancelled = true,
    this.reason = '',
    this.overriddenByBlockId,
    required this.updatedAt,
  });

  final String id;
  final String date;
  final String classSlotId;
  final bool cancelled;
  final String reason;
  final String? overriddenByBlockId;
  final DateTime updatedAt;

  ClassOverride copyWith({
    String? id,
    String? date,
    String? classSlotId,
    bool? cancelled,
    String? reason,
    Object? overriddenByBlockId = _sentinel,
    DateTime? updatedAt,
  }) {
    return ClassOverride(
      id: id ?? this.id,
      date: date ?? this.date,
      classSlotId: classSlotId ?? this.classSlotId,
      cancelled: cancelled ?? this.cancelled,
      reason: reason ?? this.reason,
      overriddenByBlockId: identical(overriddenByBlockId, _sentinel)
          ? this.overriddenByBlockId
          : overriddenByBlockId as String?,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'date': date,
    'classSlotId': classSlotId,
    'cancelled': cancelled,
    'reason': reason,
    if (overriddenByBlockId != null && overriddenByBlockId!.isNotEmpty)
      'overriddenByBlockId': overriddenByBlockId,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory ClassOverride.fromJson(Map<String, dynamic> json) {
    final blockId = json['overriddenByBlockId'];
    return ClassOverride(
      id: (json['id'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      classSlotId: (json['classSlotId'] as String?) ?? '',
      cancelled: (json['cancelled'] as bool?) ?? true,
      reason: (json['reason'] as String?) ?? '',
      overriddenByBlockId: blockId is String && blockId.isNotEmpty
          ? blockId
          : null,
      updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now().toUtc(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClassOverride &&
          other.id == id &&
          other.date == date &&
          other.classSlotId == classSlotId &&
          other.cancelled == cancelled &&
          other.reason == reason &&
          other.overriddenByBlockId == overriddenByBlockId &&
          other.updatedAt == updatedAt);

  @override
  int get hashCode => Object.hash(
    id,
    date,
    classSlotId,
    cancelled,
    reason,
    overriddenByBlockId,
    updatedAt,
  );
}

/// Root payload persisted at `<appDocsDir>/timetable.json` and mirrored to
/// `Quire/timetable.json` on Google Drive.
@immutable
class TimetableData {
  const TimetableData({
    this.classSlots = const <ClassSlot>[],
    this.holidays = const <String>[],
    this.personalBlocks = const <PersonalBlock>[],
    this.classOverrides = const <ClassOverride>[],
    required this.updatedAt,
  });

  factory TimetableData.empty() =>
      TimetableData(updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true));

  final List<ClassSlot> classSlots;
  final List<String> holidays;
  final List<PersonalBlock> personalBlocks;
  final List<ClassOverride> classOverrides;
  final DateTime updatedAt;

  TimetableData copyWith({
    List<ClassSlot>? classSlots,
    List<String>? holidays,
    List<PersonalBlock>? personalBlocks,
    List<ClassOverride>? classOverrides,
    DateTime? updatedAt,
  }) {
    return TimetableData(
      classSlots: classSlots ?? this.classSlots,
      holidays: holidays ?? this.holidays,
      personalBlocks: personalBlocks ?? this.personalBlocks,
      classOverrides: classOverrides ?? this.classOverrides,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'classSlots': classSlots.map((slot) => slot.toJson()).toList(),
    'holidays': (holidays.toSet().toList()..sort()),
    'personalBlocks': personalBlocks.map((block) => block.toJson()).toList(),
    'classOverrides': classOverrides.map((ov) => ov.toJson()).toList(),
  };

  factory TimetableData.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['classSlots'];
    final rawHolidays = json['holidays'];
    final rawBlocks = json['personalBlocks'];
    final rawOverrides = json['classOverrides'];

    return TimetableData(
      updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now().toUtc(),
      classSlots: rawSlots is List<dynamic>
          ? rawSlots
                .whereType<Map<String, dynamic>>()
                .map(ClassSlot.fromJson)
                .where((s) => s.id.isNotEmpty)
                .toList()
          : const <ClassSlot>[],
      holidays: rawHolidays is List<dynamic>
          ? (rawHolidays.whereType<String>().toSet().toList()..sort())
          : const <String>[],
      personalBlocks: rawBlocks is List<dynamic>
          ? rawBlocks
                .whereType<Map<String, dynamic>>()
                .map(PersonalBlock.fromJson)
                .where((b) => b.id.isNotEmpty)
                .toList()
          : const <PersonalBlock>[],
      classOverrides: rawOverrides is List<dynamic>
          ? rawOverrides
                .whereType<Map<String, dynamic>>()
                .map(ClassOverride.fromJson)
                .where((o) => o.id.isNotEmpty && o.classSlotId.isNotEmpty)
                .toList()
          : const <ClassOverride>[],
    );
  }
}

DateTime? _parseDate(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}

const Object _sentinel = Object();
