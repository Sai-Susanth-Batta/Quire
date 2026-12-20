import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/recurring_rule.dart';
import '../services/local_recurring_storage.dart';
import '../services/logical_date_service.dart';

/// State controller for recurring task definitions stored in `meta/recurring.json`.
class RecurringTasksProvider extends ChangeNotifier {
  RecurringTasksProvider({
    LocalRecurringStorage? storage,
    LogicalDateService? logicalDateService,
    Uuid? uuid,
    this.onRulesChanged,
  }) : _storage = storage ?? LocalRecurringStorage(),
       _logicalDateService = logicalDateService ?? LogicalDateService(),
       _uuid = uuid ?? const Uuid();

  final LocalRecurringStorage _storage;
  final LogicalDateService _logicalDateService;
  final Uuid _uuid;

  /// Optional callback fired after rules load or mutate so Today can
  /// auto-populate any newly matching rule without duplicating existing tasks.
  VoidCallback? onRulesChanged;

  bool _disposed = false;
  bool _isLoading = true;
  bool _initialized = false;
  String? _errorMessage;
  List<RecurringRule> _rules = const <RecurringRule>[];

  List<RecurringRule> get rules => List.unmodifiable(_rules);
  bool get isLoading => _isLoading;
  bool get isInitialized => _initialized;
  String? get errorMessage => _errorMessage;

  RecurringRule? ruleById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final rule in _rules) {
      if (rule.id == id) return rule;
    }
    return null;
  }

  /// Returns all active rules that match [dateKey].
  List<RecurringRule> rulesMatchingDate(String dateKey) {
    final date = _logicalDateService.parseKey(dateKey);
    return _rules.where((rule) => rule.matchesDate(date, dateKey)).toList();
  }

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      _rules = await _storage.loadRules();
      _initialized = true;
      onRulesChanged?.call();
    } on Object catch (error) {
      _errorMessage = 'Could not load recurring tasks: $error';
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<RecurringRule?> createRule({
    required String title,
    String description = '',
    required RecurrenceFrequency frequency,
    List<int> weekdays = const <int>[],
    String? startDate,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;

    final effectiveStart =
        startDate ?? _logicalDateService.activeLogicalDateKey();
    final effectiveDays = frequency == RecurrenceFrequency.weekly
        ? (weekdays.isEmpty
              ? <int>[_logicalDateService.parseKey(effectiveStart).weekday]
              : weekdays)
        : const <int>[];

    final nowUtc = _logicalDateService.now().toUtc();
    final rule = RecurringRule(
      id: _uuid.v4(),
      title: trimmed,
      description: description.trim(),
      frequency: frequency,
      weekdays: effectiveDays,
      startDate: effectiveStart,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    final next = <RecurringRule>[..._rules, rule];
    final saved = await _persistRules(next);
    return saved ? rule : null;
  }

  Future<void> updateRule(
    RecurringRule rule, {
    required String title,
    required String description,
    required RecurrenceFrequency frequency,
    required List<int> weekdays,
    bool? active,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final index = _rules.indexWhere((r) => r.id == rule.id);
    if (index == -1) return;

    final effectiveDays = frequency == RecurrenceFrequency.weekly
        ? (weekdays.isEmpty
              ? <int>[_logicalDateService.parseKey(rule.startDate).weekday]
              : weekdays)
        : const <int>[];

    final next = List<RecurringRule>.of(_rules);
    next[index] = rule.copyWith(
      title: trimmed,
      description: description.trim(),
      frequency: frequency,
      weekdays: effectiveDays,
      active: active ?? rule.active,
      updatedAt: _logicalDateService.now().toUtc(),
    );
    await _persistRules(next);
  }

  Future<void> excludeDate(String ruleId, String dateKey) async {
    final index = _rules.indexWhere((r) => r.id == ruleId);
    if (index == -1) return;
    final current = _rules[index];
    if (current.excludedDates.contains(dateKey)) return;

    final next = List<RecurringRule>.of(_rules);
    next[index] = current.copyWith(
      excludedDates: <String>[...current.excludedDates, dateKey],
      updatedAt: _logicalDateService.now().toUtc(),
    );
    await _persistRules(next);
  }

  Future<void> deleteRule(String ruleId) async {
    final next = _rules.where((r) => r.id != ruleId).toList();
    if (next.length == _rules.length) return;
    await _persistRules(next);
  }

  Future<bool> _persistRules(List<RecurringRule> next) async {
    try {
      await _storage.saveRules(next);
      _rules = next;
      _errorMessage = null;
      _notifySafely();
      onRulesChanged?.call();
      return true;
    } on Object catch (error) {
      _errorMessage = 'Could not save recurring rules: $error';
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
