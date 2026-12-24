import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/timetable.dart';
import '../services/local_timetable_storage.dart';
import '../services/logical_date_service.dart';

/// Top-level mode switch for the Timetable screen (`Class` | `Personal`).
enum TimetableViewMode { classView, personalView }

/// Compact summary rendered in the Today screen glance card.
@immutable
class TimetableGlance {
  const TimetableGlance({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.timeRange,
    required this.isLive,
    required this.isClass,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String timeRange;
  final bool isLive;
  final bool isClass;
}

/// State controller for Quire's Timetable: recurring weekly class slots,
/// per-date holidays, per-date class cancellations/overrides, and personal
/// time-boxed blocks linked to `TaskItem` IDs.
class TimetableProvider extends ChangeNotifier {
  TimetableProvider({
    LocalTimetableStorage? storage,
    LogicalDateService? logicalDateService,
    Uuid? uuid,
    this.onDataChanged,
  }) : _storage = storage ?? LocalTimetableStorage(),
       _logicalDateService = logicalDateService ?? LogicalDateService(),
       _uuid = uuid ?? const Uuid() {
    _selectedDateKey = _logicalDateService.activeLogicalDateKey();
  }

  final LocalTimetableStorage _storage;
  final LogicalDateService _logicalDateService;
  final Uuid _uuid;

  /// Fired after any local timetable mutation so Drive sync runs debounced.
  VoidCallback? onDataChanged;

  bool _disposed = false;
  bool _isLoading = true;
  String? _errorMessage;
  TimetableViewMode _viewMode = TimetableViewMode.classView;
  late String _selectedDateKey;
  TimetableData _data = TimetableData.empty();

  LogicalDateService get dateService => _logicalDateService;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  TimetableViewMode get viewMode => _viewMode;
  String get selectedDateKey => _selectedDateKey;
  DateTime get selectedDate => _logicalDateService.parseKey(_selectedDateKey);
  String get activeLogicalDateKey => _logicalDateService.activeLogicalDateKey();
  TimetableData get data => _data;

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      _data = await _storage.load();
    } on Object catch (error) {
      _errorMessage = 'Could not load timetable: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  void setViewMode(TimetableViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    _notifySafely();
  }

  void selectDate(String dateKey) {
    if (_selectedDateKey == dateKey) return;
    _selectedDateKey = dateKey;
    _notifySafely();
  }

  void goPreviousDay() {
    final prev = selectedDate.subtract(const Duration(days: 1));
    _selectedDateKey = _logicalDateService.formatKey(prev);
    _notifySafely();
  }

  void goNextDay() {
    final next = selectedDate.add(const Duration(days: 1));
    _selectedDateKey = _logicalDateService.formatKey(next);
    _notifySafely();
  }

  void jumpToToday() {
    _selectedDateKey = activeLogicalDateKey;
    _notifySafely();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  bool isHoliday(String dateKey) => _data.holidays.contains(dateKey);

  /// Returns recurring class slots for [dateKey]'s weekday, sorted by start time.
  List<ClassSlot> classSlotsForDate(String dateKey) {
    final weekday = _logicalDateService.parseKey(dateKey).weekday;
    final list = _data.classSlots
        .where((slot) => slot.weekday == weekday)
        .toList();
    list.sort(
      (a, b) => (TimetableTime.toMinutes(a.startTime) ?? 0).compareTo(
        TimetableTime.toMinutes(b.startTime) ?? 0,
      ),
    );
    return list;
  }

  /// Returns personal blocks scheduled on [dateKey], sorted by start time.
  List<PersonalBlock> personalBlocksForDate(String dateKey) {
    final list = _data.personalBlocks
        .where((block) => block.date == dateKey)
        .toList();
    list.sort(
      (a, b) => (TimetableTime.toMinutes(a.startTime) ?? 0).compareTo(
        TimetableTime.toMinutes(b.startTime) ?? 0,
      ),
    );
    return list;
  }

  ClassOverride? overrideFor(String dateKey, String classSlotId) {
    for (final ov in _data.classOverrides) {
      if (ov.date == dateKey && ov.classSlotId == classSlotId && ov.cancelled) {
        return ov;
      }
    }
    return null;
  }

  ClassSlot? slotById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final slot in _data.classSlots) {
      if (slot.id == id) return slot;
    }
    return null;
  }

  /// Finds active (non-cancelled, non-holiday) classes overlapping `[startTime, endTime)`.
  List<ClassSlot> findConflictingClasses({
    required String dateKey,
    required String startTime,
    required String endTime,
    String? ignoreSlotId,
  }) {
    if (isHoliday(dateKey)) return const <ClassSlot>[];
    return classSlotsForDate(dateKey).where((slot) {
      if (slot.id == ignoreSlotId) return false;
      if (overrideFor(dateKey, slot.id) != null) return false;
      return TimetableTime.overlaps(
        startTime,
        endTime,
        slot.startTime,
        slot.endTime,
      );
    }).toList();
  }

  Future<void> toggleHoliday(String dateKey) async {
    final nextHolidays = List<String>.of(_data.holidays);
    if (nextHolidays.contains(dateKey)) {
      nextHolidays.remove(dateKey);
    } else {
      nextHolidays.add(dateKey);
      nextHolidays.sort();
    }
    await _persist(_data.copyWith(holidays: nextHolidays));
  }

  Future<ClassSlot?> addClassSlot({
    required String subject,
    String room = '',
    required int weekday,
    required String startTime,
    required String endTime,
    ClassSlotKind kind = ClassSlotKind.lecture,
    String notes = '',
  }) async {
    final trimmed = subject.trim();
    if (trimmed.isEmpty) return null;

    final nowUtc = _logicalDateService.now().toUtc();
    final slot = ClassSlot(
      id: _uuid.v4(),
      subject: trimmed,
      room: room.trim(),
      weekday: weekday.clamp(DateTime.monday, DateTime.sunday),
      startTime: TimetableTime.normalize(startTime),
      endTime: TimetableTime.normalize(endTime),
      kind: kind,
      notes: notes.trim(),
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
    final saved = await _persist(
      _data.copyWith(classSlots: <ClassSlot>[..._data.classSlots, slot]),
    );
    return saved ? slot : null;
  }

  Future<void> updateClassSlot(ClassSlot updated) async {
    final nowUtc = _logicalDateService.now().toUtc();
    final nextSlots = _data.classSlots
        .map((s) => s.id == updated.id ? updated.copyWith(updatedAt: nowUtc) : s)
        .toList();
    await _persist(_data.copyWith(classSlots: nextSlots));
  }

  Future<void> deleteClassSlot(String slotId) async {
    final nextSlots = _data.classSlots.where((s) => s.id != slotId).toList();
    final nextOverrides = _data.classOverrides
        .where((o) => o.classSlotId != slotId)
        .toList();
    await _persist(
      _data.copyWith(classSlots: nextSlots, classOverrides: nextOverrides),
    );
  }

  Future<void> cancelClassForDate({
    required String dateKey,
    required String classSlotId,
    String reason = '',
    String? overriddenByBlockId,
  }) async {
    final nowUtc = _logicalDateService.now().toUtc();
    final existingIndex = _data.classOverrides.indexWhere(
      (o) => o.date == dateKey && o.classSlotId == classSlotId,
    );
    final nextOverrides = List<ClassOverride>.of(_data.classOverrides);
    if (existingIndex != -1) {
      nextOverrides[existingIndex] = nextOverrides[existingIndex].copyWith(
        cancelled: true,
        reason: reason.trim(),
        overriddenByBlockId: overriddenByBlockId,
        updatedAt: nowUtc,
      );
    } else {
      nextOverrides.add(
        ClassOverride(
          id: _uuid.v4(),
          date: dateKey,
          classSlotId: classSlotId,
          cancelled: true,
          reason: reason.trim(),
          overriddenByBlockId: overriddenByBlockId,
          updatedAt: nowUtc,
        ),
      );
    }
    await _persist(_data.copyWith(classOverrides: nextOverrides));
  }

  Future<void> restoreClassForDate({
    required String dateKey,
    required String classSlotId,
  }) async {
    final nextOverrides = _data.classOverrides
        .where((o) => !(o.date == dateKey && o.classSlotId == classSlotId))
        .toList();
    if (nextOverrides.length == _data.classOverrides.length) return;
    await _persist(_data.copyWith(classOverrides: nextOverrides));
  }

  Future<PersonalBlock?> upsertPersonalBlock({
    String? existingId,
    required String date,
    required String title,
    required String startTime,
    required String endTime,
    String? linkedTaskId,
    String? linkedTaskDate,
    String? replacesClassSlotId,
    String? replacesSubject,
    String notes = '',
    List<ClassSlot> cancelClasses = const <ClassSlot>[],
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;

    final nowUtc = _logicalDateService.now().toUtc();
    final id = existingId ?? _uuid.v4();
    final existing = existingId == null
        ? null
        : _data.personalBlocks.where((b) => b.id == existingId).firstOrNull;

    final primaryReplaced = cancelClasses.isNotEmpty
        ? cancelClasses.first
        : null;
    final effectiveReplacesId = primaryReplaced?.id ?? replacesClassSlotId;
    final effectiveReplacesSubject =
        primaryReplaced?.subject ?? replacesSubject;

    final block = PersonalBlock(
      id: id,
      date: date,
      title: trimmed,
      startTime: TimetableTime.normalize(startTime),
      endTime: TimetableTime.normalize(endTime),
      linkedTaskId: linkedTaskId,
      linkedTaskDate: linkedTaskId != null ? (linkedTaskDate ?? date) : null,
      replacesClassSlotId: effectiveReplacesId,
      replacesSubject: effectiveReplacesSubject,
      notes: notes.trim(),
      createdAt: existing?.createdAt ?? nowUtc,
      updatedAt: nowUtc,
    );

    final nextBlocks = existing == null
        ? <PersonalBlock>[..._data.personalBlocks, block]
        : _data.personalBlocks.map((b) => b.id == id ? block : b).toList();

    final nextOverrides = List<ClassOverride>.of(_data.classOverrides);
    for (final slot in cancelClasses) {
      final idx = nextOverrides.indexWhere(
        (o) => o.date == date && o.classSlotId == slot.id,
      );
      if (idx != -1) {
        nextOverrides[idx] = nextOverrides[idx].copyWith(
          cancelled: true,
          reason: 'Replaced by $trimmed',
          overriddenByBlockId: id,
          updatedAt: nowUtc,
        );
      } else {
        nextOverrides.add(
          ClassOverride(
            id: _uuid.v4(),
            date: date,
            classSlotId: slot.id,
            cancelled: true,
            reason: 'Replaced by $trimmed',
            overriddenByBlockId: id,
            updatedAt: nowUtc,
          ),
        );
      }
    }

    final saved = await _persist(
      _data.copyWith(
        personalBlocks: nextBlocks,
        classOverrides: nextOverrides,
      ),
    );
    return saved ? block : null;
  }

  /// Syncs a renamed task title into any personal blocks linked to [taskId].
  Future<void> syncLinkedTaskTitle(String taskId, String newTitle) async {
    final hasMatch = _data.personalBlocks.any((b) => b.linkedTaskId == taskId);
    if (!hasMatch) return;

    final nowUtc = _logicalDateService.now().toUtc();
    final nextBlocks = _data.personalBlocks
        .map(
          (b) => b.linkedTaskId == taskId && b.title != newTitle
              ? b.copyWith(title: newTitle, updatedAt: nowUtc)
              : b,
        )
        .toList();
    await _persist(_data.copyWith(personalBlocks: nextBlocks));
  }

  Future<PersonalBlock?> deletePersonalBlock(
    String blockId, {
    bool restoreOverriddenClass = false,
  }) async {
    final target = _data.personalBlocks
        .where((b) => b.id == blockId)
        .firstOrNull;
    if (target == null) return null;

    final nextBlocks = _data.personalBlocks
        .where((b) => b.id != blockId)
        .toList();
    var nextOverrides = _data.classOverrides;
    if (restoreOverriddenClass) {
      nextOverrides = _data.classOverrides.where((o) {
        if (o.overriddenByBlockId == blockId) return false;
        if (target.replacesClassSlotId != null &&
            o.date == target.date &&
            o.classSlotId == target.replacesClassSlotId) {
          return false;
        }
        return true;
      }).toList();
    }

    await _persist(
      _data.copyWith(
        personalBlocks: nextBlocks,
        classOverrides: nextOverrides,
      ),
    );
    return target;
  }

  /// Computes the current or next class/personal block for the Today glance card.
  TimetableGlance? glanceForNow([DateTime? instant]) {
    final now = (instant ?? _logicalDateService.now()).toLocal();
    final dateKey = _logicalDateService.activeLogicalDateKey(now);
    final nowMins = now.hour * 60 + now.minute;

    final holiday = isHoliday(dateKey);
    final activeClasses = holiday
        ? const <ClassSlot>[]
        : classSlotsForDate(dateKey)
              .where((slot) => overrideFor(dateKey, slot.id) == null)
              .toList();
    final blocks = personalBlocksForDate(dateKey);

    // 1. Check live class right now.
    for (final slot in activeClasses) {
      final start = TimetableTime.toMinutes(slot.startTime);
      final end = TimetableTime.toMinutes(slot.endTime);
      if (start != null && end != null && nowMins >= start && nowMins < end) {
        return TimetableGlance(
          badge: 'In class now',
          title: slot.subject,
          subtitle: slot.room.isNotEmpty
              ? '${slot.kind.label} · ${slot.room}'
              : slot.kind.label,
          timeRange: TimetableTime.formatRange(slot.startTime, slot.endTime),
          isLive: true,
          isClass: true,
        );
      }
    }

    // 2. Check live personal block right now.
    for (final block in blocks) {
      final start = TimetableTime.toMinutes(block.startTime);
      final end = TimetableTime.toMinutes(block.endTime);
      if (start != null && end != null && nowMins >= start && nowMins < end) {
        return TimetableGlance(
          badge: 'Active block',
          title: block.title,
          subtitle: block.replacesSubject != null
              ? 'Replaces ${block.replacesSubject}'
              : 'Personal schedule',
          timeRange: TimetableTime.formatRange(block.startTime, block.endTime),
          isLive: true,
          isClass: false,
        );
      }
    }

    // 3. Earliest upcoming class or personal block today.
    ({int start, TimetableGlance glance})? earliest;
    for (final slot in activeClasses) {
      final start = TimetableTime.toMinutes(slot.startTime);
      if (start == null || start <= nowMins) continue;
      if (earliest == null || start < earliest.start) {
        earliest = (
          start: start,
          glance: TimetableGlance(
            badge: 'Next class',
            title: slot.subject,
            subtitle: slot.room.isNotEmpty
                ? '${slot.kind.label} · ${slot.room}'
                : slot.kind.label,
            timeRange: TimetableTime.formatRange(slot.startTime, slot.endTime),
            isLive: false,
            isClass: true,
          ),
        );
      }
    }

    for (final block in blocks) {
      final start = TimetableTime.toMinutes(block.startTime);
      if (start == null || start <= nowMins) continue;
      if (earliest == null || start < earliest.start) {
        earliest = (
          start: start,
          glance: TimetableGlance(
            badge: 'Next block',
            title: block.title,
            subtitle: block.replacesSubject != null
                ? 'Replaces ${block.replacesSubject}'
                : 'Personal schedule',
            timeRange: TimetableTime.formatRange(
              block.startTime,
              block.endTime,
            ),
            isLive: false,
            isClass: false,
          ),
        );
      }
    }

    return earliest?.glance;
  }

  Future<bool> _persist(TimetableData next) async {
    final stamped = next.copyWith(
      updatedAt: _logicalDateService.now().toUtc(),
    );
    try {
      await _storage.save(stamped);
      _data = stamped;
      _errorMessage = null;
      _notifySafely();
      onDataChanged?.call();
      return true;
    } on Object catch (error) {
      _errorMessage = 'Could not save timetable: $error';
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
