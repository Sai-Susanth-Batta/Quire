import 'package:material_ui/material_ui.dart';

import '../models/recurring_rule.dart';
import '../models/task_item.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import 'recurrence_picker.dart';

/// Result returned from [TaskDetailModal] when the user saves changes.
@immutable
class TaskDetailSaveResult {
  const TaskDetailSaveResult({
    required this.title,
    required this.description,
    required this.isDeadline,
    required this.deadlineTime,
    this.reminderTime,
    this.newRecurrenceFrequency,
    this.newRecurrenceWeekdays = const <int>[],
    this.updateExistingRule = false,
    this.deleteExistingRule = false,
  });

  final String title;
  final String description;
  final bool isDeadline;
  final String? deadlineTime;
  final String? reminderTime;
  final RecurrenceFrequency? newRecurrenceFrequency;
  final List<int> newRecurrenceWeekdays;
  final bool updateExistingRule;
  final bool deleteExistingRule;
}

/// Opens a compact floating modal (desktop) or bottom sheet (mobile) to view
/// and edit a task's title, plain-text description, deadline flag/time, and
/// recurrence rule settings.
Future<void> showTaskDetailModal(
  BuildContext context, {
  required TaskItem task,
  required bool isActiveOrFuture,
  required DateTime taskDate,
  RecurringRule? linkedRule,
  required Future<void> Function(TaskDetailSaveResult result) onSave,
  VoidCallback? onToggleCompleted,
  Future<void> Function()? onRemove,
  Future<void> Function()? onDrop,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;

  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _TaskDetailContent(
          task: task,
          isActiveOrFuture: isActiveOrFuture,
          taskDate: taskDate,
          linkedRule: linkedRule,
          showHandle: false,
          onSave: onSave,
          onToggleCompleted: onToggleCompleted,
          onRemove: onRemove,
          onDrop: onDrop,
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _TaskDetailContent(
          task: task,
          isActiveOrFuture: isActiveOrFuture,
          taskDate: taskDate,
          linkedRule: linkedRule,
          showHandle: true,
          onSave: onSave,
          onToggleCompleted: onToggleCompleted,
          onRemove: onRemove,
          onDrop: onDrop,
        ),
      ),
    ),
  );
}

class _TaskDetailContent extends StatefulWidget {
  const _TaskDetailContent({
    required this.task,
    required this.isActiveOrFuture,
    required this.taskDate,
    this.linkedRule,
    required this.showHandle,
    required this.onSave,
    this.onToggleCompleted,
    this.onRemove,
    this.onDrop,
  });

  final TaskItem task;
  final bool isActiveOrFuture;
  final DateTime taskDate;
  final RecurringRule? linkedRule;
  final bool showHandle;
  final Future<void> Function(TaskDetailSaveResult result) onSave;
  final VoidCallback? onToggleCompleted;
  final Future<void> Function()? onRemove;
  final Future<void> Function()? onDrop;

  @override
  State<_TaskDetailContent> createState() => _TaskDetailContentState();
}

class _TaskDetailContentState extends State<_TaskDetailContent> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late bool _completed;
  late bool _isDeadline;
  String? _deadlineTime;
  String? _reminderTime;

  bool _recurrenceExpanded = false;
  bool _deleteRule = false;
  late RecurrenceFrequency _frequency;
  late List<int> _weekdays;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task.title);
    _descriptionController = TextEditingController(
      text: widget.task.description,
    );
    _completed = widget.task.completed;
    _isDeadline = widget.task.isDeadline;
    _deadlineTime = widget.task.deadlineTime;
    _reminderTime = widget.task.reminderTime;

    final existing = widget.linkedRule;
    if (existing != null) {
      _frequency = existing.frequency;
      _weekdays = existing.weekdays.isNotEmpty
          ? List<int>.of(existing.weekdays)
          : <int>[widget.taskDate.weekday];
    } else {
      _frequency = RecurrenceFrequency.weekly;
      _weekdays = <int>[widget.taskDate.weekday];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadlineTime() async {
    TimeOfDay initial = const TimeOfDay(hour: 17, minute: 0);
    final raw = _deadlineTime;
    if (raw != null && raw.contains(':')) {
      final parts = raw.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        initial = TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
      }
    }

    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _deadlineTime = '$hh:$mm');
  }

  Future<void> _pickReminderTime() async {
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    final raw = _reminderTime;
    if (raw != null && raw.contains(':')) {
      final parts = raw.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        initial = TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
      }
    }

    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _reminderTime = '$hh:$mm');
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      final hasExisting = widget.linkedRule != null;
      await widget.onSave(
        TaskDetailSaveResult(
          title: title,
          description: _descriptionController.text,
          isDeadline: _isDeadline,
          deadlineTime: _isDeadline ? _deadlineTime : null,
          reminderTime: _reminderTime,
          deleteExistingRule: hasExisting && _deleteRule,
          updateExistingRule: hasExisting && !_deleteRule && _recurrenceExpanded,
          newRecurrenceFrequency: _recurrenceExpanded && !_deleteRule
              ? _frequency
              : null,
          newRecurrenceWeekdays: _recurrenceExpanded && !_deleteRule
              ? List<int>.of(_weekdays)
              : const <int>[],
        ),
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _runFooterAction(Future<void> Function()? action) async {
    if (action == null || _saving) return;
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final canSave = _titleController.text.trim().isNotEmpty && !_saving;
    final existingRule = widget.linkedRule;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 490),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, widget.showHandle ? 12 : 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showHandle) ...[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isActiveOrFuture
                        ? colors.accentSoft
                        : colors.warningSoft,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                    border: Border.all(
                      color: widget.isActiveOrFuture
                          ? colors.accent.withValues(alpha: 0.25)
                          : colors.warning.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        widget.isActiveOrFuture
                            ? Icons.event_outlined
                            : Icons.history_rounded,
                        size: 13,
                        color: widget.isActiveOrFuture
                            ? colors.accent
                            : colors.warning,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.task.date,
                        style: QuireTypography.mono(
                          color: widget.isActiveOrFuture
                              ? colors.accent
                              : colors.warning,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.onToggleCompleted != null)
                  ActionChip(
                    avatar: Icon(
                      _completed
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: _completed ? colors.accent : colors.textMuted,
                    ),
                    label: Text(_completed ? 'Done' : 'Active'),
                    backgroundColor: colors.surface,
                    side: BorderSide(color: colors.border),
                    shape: const StadiumBorder(),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: _completed ? colors.accent : colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    onPressed: () {
                      setState(() => _completed = !_completed);
                      widget.onToggleCompleted?.call();
                    },
                  ),
                const Spacer(),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              style: textTheme.titleMedium?.copyWith(
                fontSize: 17,
                color: colors.textPrimary,
              ),
              decoration: InputDecoration(
                labelText: 'Task',
                labelStyle: textTheme.labelMedium,
                hintText: 'Task title',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
              style: textTheme.bodyLarge?.copyWith(
                fontSize: 14,
                color: colors.textPrimary,
              ),
              decoration: InputDecoration(
                labelText: 'Description',
                alignLabelWithHint: true,
                labelStyle: textTheme.labelMedium,
                hintText: 'Add plain-text notes, context, or next steps…',
              ),
            ),
            const SizedBox(height: 14),
            // Deadline & Recurrence controls
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        selected: _isDeadline,
                        avatar: Icon(
                          Icons.flag_outlined,
                          size: 15,
                          color: _isDeadline
                              ? colors.warning
                              : colors.textMuted,
                        ),
                        label: const Text('Deadline'),
                        selectedColor: colors.warningSoft,
                        backgroundColor: colors.elevated,
                        side: BorderSide(
                          color: _isDeadline
                              ? colors.warning.withValues(alpha: 0.4)
                              : colors.border,
                        ),
                        shape: const StadiumBorder(),
                        showCheckmark: false,
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: _isDeadline
                              ? colors.warning
                              : colors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (value) => setState(() {
                          _isDeadline = value;
                          if (!value) _deadlineTime = null;
                        }),
                      ),
                      if (_isDeadline)
                        ActionChip(
                          avatar: Icon(
                            Icons.schedule_rounded,
                            size: 15,
                            color: _deadlineTime != null
                                ? colors.warning
                                : colors.textMuted,
                          ),
                          label: Text(_deadlineTime ?? 'Pick time'),
                          backgroundColor: colors.elevated,
                          side: BorderSide(color: colors.border),
                          shape: const StadiumBorder(),
                          labelStyle: _deadlineTime != null
                              ? QuireTypography.mono(
                                  color: colors.warning,
                                  fontSize: 11.5,
                                )
                              : textTheme.labelMedium,
                          onPressed: _pickDeadlineTime,
                        ),
                      if (_isDeadline && _deadlineTime != null)
                        IconButton(
                          tooltip: 'Clear time',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _deadlineTime = null),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: colors.textMuted,
                          ),
                        ),
                      ActionChip(
                        avatar: Icon(
                          Icons.notifications_outlined,
                          size: 15,
                          color: _reminderTime != null
                              ? colors.accent
                              : colors.textMuted,
                        ),
                        label: Text(_reminderTime ?? 'Remind me'),
                        backgroundColor: _reminderTime != null
                            ? colors.accentSoft
                            : colors.elevated,
                        side: BorderSide(
                          color: _reminderTime != null
                              ? colors.accent.withValues(alpha: 0.35)
                              : colors.border,
                        ),
                        shape: const StadiumBorder(),
                        labelStyle: _reminderTime != null
                            ? QuireTypography.mono(
                                color: colors.accent,
                                fontSize: 11.5,
                              )
                            : textTheme.labelMedium,
                        onPressed: _pickReminderTime,
                      ),
                      if (_reminderTime != null)
                        IconButton(
                          tooltip: 'Clear reminder',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _reminderTime = null),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: colors.textMuted,
                          ),
                        ),
                    ],
                  ),
                  Divider(color: colors.subtleDivider, height: 18),
                  if (existingRule != null && !_deleteRule) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 16,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            existingRule.humanLabel,
                            style: textTheme.labelLarge?.copyWith(
                              fontSize: 13,
                              color: colors.accent,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(
                            () => _recurrenceExpanded = !_recurrenceExpanded,
                          ),
                          child: Text(_recurrenceExpanded ? 'Done' : 'Edit'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _deleteRule = true;
                            _recurrenceExpanded = false;
                          }),
                          child: Text(
                            'Delete rule',
                            style: TextStyle(color: colors.danger),
                          ),
                        ),
                      ],
                    ),
                  ] else if (_deleteRule) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Recurrence rule will be deleted on Save.',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.danger,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _deleteRule = false),
                          child: const Text('Undo'),
                        ),
                      ],
                    ),
                  ] else ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(QuireRadius.pill),
                      onTap: () => setState(
                        () => _recurrenceExpanded = !_recurrenceExpanded,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.repeat_rounded,
                              size: 16,
                              color: _recurrenceExpanded
                                  ? colors.accent
                                  : colors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _recurrenceExpanded
                                    ? 'Repeat rule (created on Save)'
                                    : 'Make recurring',
                                style: textTheme.labelLarge?.copyWith(
                                  fontSize: 13,
                                  color: _recurrenceExpanded
                                      ? colors.accent
                                      : colors.textMuted,
                                ),
                              ),
                            ),
                            Icon(
                              _recurrenceExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: colors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_recurrenceExpanded && !_deleteRule) ...[
                    const SizedBox(height: 10),
                    RecurrencePicker(
                      frequency: _frequency,
                      weekdays: _weekdays,
                      onFrequencyChanged: (freq) =>
                          setState(() => _frequency = freq),
                      onWeekdaysChanged: (days) =>
                          setState(() => _weekdays = days),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (widget.isActiveOrFuture && widget.onRemove != null)
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _runFooterAction(widget.onRemove),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: colors.danger,
                    ),
                    label: Text(
                      'Remove',
                      style: textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        color: colors.danger,
                      ),
                    ),
                  )
                else if (!widget.isActiveOrFuture && widget.onDrop != null)
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _runFooterAction(widget.onDrop),
                    icon: Icon(
                      Icons.archive_outlined,
                      size: 17,
                      color: colors.danger,
                    ),
                    label: Text(
                      'Drop',
                      style: textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        color: colors.danger,
                      ),
                    ),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canSave ? _save : null,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
