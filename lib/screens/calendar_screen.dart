import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/recurring_rule.dart';
import '../models/task_item.dart';
import '../providers/calendar_provider.dart';
import '../providers/recurring_tasks_provider.dart';
import '../providers/timetable_provider.dart';
import '../services/local_task_storage.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_modal.dart';

/// Calendar screen with Month and Week views, task & deadline indicator dots,
/// and direct past/future date scheduling.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  static final DateFormat _monthFormat = DateFormat('MMMM');
  static final DateFormat _weekRangeFormat = DateFormat('MMM d');
  static const List<String> _weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  List<DateTime> _monthDays(DateTime focused) {
    final firstOfMonth = DateTime(focused.year, focused.month, 1);
    final leadingBlanks = firstOfMonth.weekday - 1; // Mon = 0 .. Sun = 6
    final start = firstOfMonth.subtract(Duration(days: leadingBlanks));
    final lastOfMonth = DateTime(focused.year, focused.month + 1, 0);
    final totalNeeded = leadingBlanks + lastOfMonth.day;
    final rows = (totalNeeded / 7).ceil();
    final cellCount = rows * 7;
    return List<DateTime>.generate(
      cellCount,
      (index) => DateTime(start.year, start.month, start.day + index),
    );
  }

  List<DateTime> _weekDays(DateTime focused) {
    final start = DateTime(
      focused.year,
      focused.month,
      focused.day - (focused.weekday - 1),
    );
    return List<DateTime>.generate(
      7,
      (index) => DateTime(start.year, start.month, start.day + index),
    );
  }

  String _rangeLabel(CalendarProvider calendar) {
    if (calendar.viewMode == CalendarViewMode.month) {
      return _monthFormat.format(calendar.focusedDate);
    }
    final days = _weekDays(calendar.focusedDate);
    final first = days.first;
    final last = days.last;
    return '${_weekRangeFormat.format(first)} – ${_weekRangeFormat.format(last)}';
  }

  Future<void> _openTaskModal(
    BuildContext context,
    CalendarProvider calendar,
    RecurringTasksProvider recurring,
    TaskItem task,
  ) {
    final isPast = task.date.compareTo(calendar.activeLogicalDateKey) < 0;
    final existingRule = recurring.ruleById(task.recurringRuleId);
    final taskDate = calendar.dateService.parseKey(task.date);

    return showTaskDetailModal(
      context,
      task: task,
      isActiveOrFuture: !isPast,
      taskDate: taskDate,
      linkedRule: existingRule,
      onToggleCompleted: task.dropped
          ? null
          : () => calendar.toggleTaskCompleted(task),
      onSave: (result) async {
        String? nextRuleId = task.recurringRuleId;
        if (result.deleteExistingRule && existingRule != null) {
          await recurring.deleteRule(existingRule.id);
          nextRuleId = null;
        } else if (result.updateExistingRule &&
            existingRule != null &&
            result.newRecurrenceFrequency != null) {
          await recurring.updateRule(
            existingRule,
            title: result.title,
            description: result.description,
            frequency: result.newRecurrenceFrequency!,
            weekdays: result.newRecurrenceWeekdays,
          );
        } else if (existingRule == null &&
            result.newRecurrenceFrequency != null) {
          final created = await recurring.createRule(
            title: result.title,
            description: result.description,
            frequency: result.newRecurrenceFrequency!,
            weekdays: result.newRecurrenceWeekdays,
            startDate: task.date,
          );
          if (created != null) {
            nextRuleId = created.id;
          }
        }

        await calendar.updateTask(
          task,
          title: result.title,
          description: result.description,
          isDeadline: result.isDeadline,
          deadlineTime: result.deadlineTime,
          reminderTime: result.reminderTime,
          recurringRuleId: nextRuleId,
        );
        if (context.mounted) {
          await context.read<TimetableProvider>().syncLinkedTaskTitle(
            task.id,
            result.title,
          );
        }
      },
      onRemove: !isPast ? () => calendar.removeUpcomingOrTodayTask(task) : null,
      onDrop: isPast && !task.dropped ? () => calendar.dropTask(task) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return Consumer2<CalendarProvider, RecurringTasksProvider>(
      builder: (context, calendar, recurring, _) {
        final activeKey = calendar.activeLogicalDateKey;
        final selectedKey = calendar.selectedDateKey;
        final selectedDate = calendar.selectedDate;
        final gridDays = calendar.viewMode == CalendarViewMode.month
            ? _monthDays(calendar.focusedDate)
            : _weekDays(calendar.focusedDate);
        final selectedTasks = calendar.selectedDateTasks;
        final isFuture = selectedKey.compareTo(activeKey) > 0;
        final isPast = selectedKey.compareTo(activeKey) < 0;
        final existingRuleIds = selectedTasks
            .map((t) => t.recurringRuleId)
            .whereType<String>()
            .toSet();
        final previewRules = isFuture
            ? recurring
                  .rulesMatchingDate(selectedKey)
                  .where((r) => !existingRuleIds.contains(r.id))
                  .toList()
            : const <RecurringRule>[];

        return ListView(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 36 : 20,
            isDesktop ? 42 : 16,
            isDesktop ? 36 : 20,
            isDesktop ? 56 : 116,
          ),
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 12,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text('Calendar', style: textTheme.headlineLarge),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        'looking ahead',
                        style: QuireTypography.editorial(
                          color: colors.textMuted,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ViewModeToggle(
                      mode: calendar.viewMode,
                      onChanged: calendar.setViewMode,
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: calendar.jumpToToday,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text('Today'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.card),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous',
                        visualDensity: VisualDensity.compact,
                        onPressed: calendar.goPrevious,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: colors.textMuted,
                        ),
                      ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _rangeLabel(calendar),
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${calendar.focusedDate.year}',
                              style: QuireTypography.mono(
                                color: colors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next',
                        visualDensity: VisualDensity.compact,
                        onPressed: calendar.goNext,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final label in _weekdayLabels)
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              style: QuireTypography.mono(
                                color: colors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var row = 0; row < gridDays.length ~/ 7; row++) ...[
                    if (row > 0) const SizedBox(height: 4),
                    Row(
                      children: [
                        for (var col = 0; col < 7; col++)
                          Expanded(
                            child: _CalendarDayCell(
                              date: gridDays[row * 7 + col],
                              dateKey: calendar.dateService.formatKey(
                                gridDays[row * 7 + col],
                              ),
                              inFocusedMonth:
                                  calendar.viewMode == CalendarViewMode.week ||
                                  gridDays[row * 7 + col].month ==
                                      calendar.focusedDate.month,
                              activeKey: activeKey,
                              selectedKey: selectedKey,
                              summary:
                                  calendar.summaries[calendar.dateService
                                      .formatKey(gridDays[row * 7 + col])],
                              hasRecurringPreview: _dateHasRecurring(
                                recurring,
                                gridDays[row * 7 + col],
                                calendar.dateService.formatKey(
                                  gridDays[row * 7 + col],
                                ),
                                activeKey,
                              ),
                              onTap: (key) => calendar.selectDate(key),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _LegendDot(color: colors.accent, label: 'Task'),
                      _LegendDot(color: colors.warning, label: 'Deadline'),
                      _LegendDot(
                        color: colors.textMuted.withValues(alpha: 0.45),
                        label: 'Recurring / done',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  calendar.dateService.formatHeaderLabel(selectedKey),
                  style: textTheme.titleMedium?.copyWith(fontSize: 17),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    selectedKey,
                    style: QuireTypography.mono(
                      color: colors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selectedKey == activeKey
                        ? colors.accentSoft
                        : (isFuture ? colors.surface : colors.warningSoft),
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                  ),
                  child: Text(
                    selectedKey == activeKey
                        ? 'Active Today'
                        : (isFuture ? 'Upcoming' : 'Past'),
                    style: textTheme.labelMedium?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selectedKey == activeKey
                          ? colors.accent
                          : (isFuture ? colors.textMuted : colors.warning),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            QuickAddBar(
              hintText: isPast
                  ? 'Add a task record for $selectedKey…'
                  : 'Schedule task or deadline for $selectedKey…',
              defaultWeekday: selectedDate.weekday,
              showDeadlineOption: true,
              showRecurrenceOption: !isPast,
              onSubmit: (payload) async {
                String? ruleId;
                if (payload.recurrenceFrequency != null) {
                  final rule = await recurring.createRule(
                    title: payload.title,
                    frequency: payload.recurrenceFrequency!,
                    weekdays: payload.weekdays,
                    startDate: selectedKey,
                  );
                  ruleId = rule?.id;
                  if (rule != null && selectedKey == activeKey) {
                    return;
                  }
                }
                await calendar.addTaskForSelectedDate(
                  payload.title,
                  isDeadline: payload.isDeadline,
                  deadlineTime: payload.deadlineTime,
                  reminderTime: payload.reminderTime,
                  recurringRuleId: ruleId,
                );
              },
            ),
            const SizedBox(height: 16),
            if (selectedTasks.isEmpty && previewRules.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                  border: Border.all(color: colors.subtleDivider),
                ),
                child: Text(
                  'Nothing scheduled for this day.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
                ),
              )
            else ...[
              for (var i = 0; i < selectedTasks.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                TaskCard(
                  task: selectedTasks[i],
                  recurrenceLabel: recurring
                      .ruleById(selectedTasks[i].recurringRuleId)
                      ?.humanLabel,
                  onToggle: () => calendar.toggleTaskCompleted(selectedTasks[i]),
                  onTap: () => _openTaskModal(
                    context,
                    calendar,
                    recurring,
                    selectedTasks[i],
                  ),
                ),
              ],
              if (previewRules.isNotEmpty) ...[
                if (selectedTasks.isNotEmpty) const SizedBox(height: 14),
                for (var i = 0; i < previewRules.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _RecurringPreviewCard(rule: previewRules[i]),
                ],
              ],
            ],
          ],
        );
      },
    );
  }

  bool _dateHasRecurring(
    RecurringTasksProvider recurring,
    DateTime date,
    String key,
    String activeKey,
  ) {
    if (key.compareTo(activeKey) <= 0) return false;
    return recurring.rules.any((rule) => rule.matchesDate(date, key));
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.mode, required this.onChanged});

  final CalendarViewMode mode;
  final ValueChanged<CalendarViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeSegment(
            label: 'Month',
            selected: mode == CalendarViewMode.month,
            onTap: () => onChanged(CalendarViewMode.month),
          ),
          _ModeSegment(
            label: 'Week',
            selected: mode == CalendarViewMode.week,
            onTap: () => onChanged(CalendarViewMode.week),
          ),
        ],
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Material(
      color: selected ? colors.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? colors.accent : colors.textMuted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.date,
    required this.dateKey,
    required this.inFocusedMonth,
    required this.activeKey,
    required this.selectedKey,
    required this.summary,
    required this.hasRecurringPreview,
    required this.onTap,
  });

  final DateTime date;
  final String dateKey;
  final bool inFocusedMonth;
  final String activeKey;
  final String selectedKey;
  final DateTaskSummary? summary;
  final bool hasRecurringPreview;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final isSelected = dateKey == selectedKey;
    final isToday = dateKey == activeKey;
    final hasActive = summary?.hasActive ?? false;
    final hasDeadline = summary?.hasDeadline ?? false;
    final allDone = summary?.allCompleted ?? false;

    final textColor = isSelected
        ? colors.onAccent
        : (isToday
              ? colors.accent
              : (inFocusedMonth
                    ? colors.textPrimary
                    : colors.textMuted.withValues(alpha: 0.42)));

    return InkWell(
      onTap: () => onTap(dateKey),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: isToday && !isSelected
              ? Border.all(color: colors.accent.withValues(alpha: 0.65))
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: QuireTypography.mono(
                color: textColor,
                fontSize: 12.5,
                fontWeight: isSelected || isToday
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 5,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasDeadline)
                    _dot(isSelected ? colors.onAccent : colors.warning),
                  if (hasDeadline && hasActive) const SizedBox(width: 3),
                  if (hasActive)
                    _dot(isSelected ? colors.onAccent : colors.accent),
                  if (!hasActive && !hasDeadline && (allDone || hasRecurringPreview))
                    _dot(
                      isSelected
                          ? colors.onAccent.withValues(alpha: 0.7)
                          : colors.textMuted.withValues(alpha: 0.45),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) {
    return Container(
      width: 4.5,
      height: 4.5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontSize: 11,
            color: colors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _RecurringPreviewCard extends StatelessWidget {
  const _RecurringPreviewCard({required this.rule});

  final RecurringRule rule;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        border: Border.all(color: colors.subtleDivider),
      ),
      child: Row(
        children: [
          Icon(Icons.repeat_rounded, size: 16, color: colors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              rule.title,
              style: textTheme.bodyLarge?.copyWith(
                fontSize: 14,
                color: colors.textMuted,
              ),
            ),
          ),
          Text(
            rule.humanLabel,
            style: textTheme.labelMedium?.copyWith(
              fontSize: 11,
              color: colors.accent,
            ),
          ),
        ],
      ),
    );
  }
}
