import 'package:material_ui/material_ui.dart';

import '../models/task_item.dart';
import '../models/timetable.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Result returned from [showClassSlotDialog].
@immutable
class ClassSlotFormResult {
  const ClassSlotFormResult({
    required this.subject,
    required this.room,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.kind,
    required this.notes,
  });

  final String subject;
  final String room;
  final int weekday;
  final String startTime;
  final String endTime;
  final ClassSlotKind kind;
  final String notes;
}

/// Result returned from [showPersonalBlockDialog].
@immutable
class PersonalBlockFormResult {
  const PersonalBlockFormResult({
    required this.date,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.notes,
    this.linkedTaskId,
    this.linkedTaskDate,
    this.createLinkedTask = false,
    this.cancelConflicts = const <ClassSlot>[],
  });

  final String date;
  final String title;
  final String startTime;
  final String endTime;
  final String notes;
  final String? linkedTaskId;
  final String? linkedTaskDate;
  final bool createLinkedTask;
  final List<ClassSlot> cancelConflicts;
}

Future<ClassSlotFormResult?> showClassSlotDialog(
  BuildContext context, {
  ClassSlot? existing,
  required int defaultWeekday,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<ClassSlotFormResult>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _ClassSlotForm(
          existing: existing,
          defaultWeekday: defaultWeekday,
          showHandle: false,
        ),
      ),
    );
  }
  return showModalBottomSheet<ClassSlotFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _ClassSlotForm(
          existing: existing,
          defaultWeekday: defaultWeekday,
          showHandle: true,
        ),
      ),
    ),
  );
}

Future<PersonalBlockFormResult?> showPersonalBlockDialog(
  BuildContext context, {
  PersonalBlock? existing,
  required String selectedDateKey,
  required List<TaskItem> availableTasks,
  required List<ClassSlot> Function(
    String dateKey,
    String startTime,
    String endTime,
  )
  findConflicts,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<PersonalBlockFormResult>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _PersonalBlockForm(
          existing: existing,
          selectedDateKey: selectedDateKey,
          availableTasks: availableTasks,
          findConflicts: findConflicts,
          showHandle: false,
        ),
      ),
    );
  }
  return showModalBottomSheet<PersonalBlockFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _PersonalBlockForm(
          existing: existing,
          selectedDateKey: selectedDateKey,
          availableTasks: availableTasks,
          findConflicts: findConflicts,
          showHandle: true,
        ),
      ),
    ),
  );
}

/// Prompts the user to restore an overridden class after moving or deleting a
/// personal block that replaced it.
Future<bool> showRestoreClassPrompt(
  BuildContext context, {
  required String subjectName,
  required String dateKey,
  required bool wasMoved,
}) async {
  final verb = wasMoved ? 'moved' : 'removed';
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Restore $subjectName?'),
      content: Text(
        'You $verb the block that replaced $subjectName on $dateKey. '
        'Would you like to restore that class for this date?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep cancelled'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Restore class'),
        ),
      ],
    ),
  );
  return result == true;
}

class _ClassSlotForm extends StatefulWidget {
  const _ClassSlotForm({
    this.existing,
    required this.defaultWeekday,
    required this.showHandle,
  });

  final ClassSlot? existing;
  final int defaultWeekday;
  final bool showHandle;

  @override
  State<_ClassSlotForm> createState() => _ClassSlotFormState();
}

class _ClassSlotFormState extends State<_ClassSlotForm> {
  static const List<({int iso, String label})> _days = [
    (iso: DateTime.monday, label: 'M'),
    (iso: DateTime.tuesday, label: 'T'),
    (iso: DateTime.wednesday, label: 'W'),
    (iso: DateTime.thursday, label: 'T'),
    (iso: DateTime.friday, label: 'F'),
    (iso: DateTime.saturday, label: 'S'),
    (iso: DateTime.sunday, label: 'S'),
  ];

  late final TextEditingController _subjectController;
  late final TextEditingController _roomController;
  late final TextEditingController _notesController;
  late int _weekday;
  late String _startTime;
  late String _endTime;
  late ClassSlotKind _kind;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _subjectController = TextEditingController(text: e?.subject ?? '');
    _roomController = TextEditingController(text: e?.room ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');
    _weekday = e?.weekday ?? widget.defaultWeekday;
    _startTime = e?.startTime ?? '09:00';
    _endTime = e?.endTime ?? '10:00';
    _kind = e?.kind ?? ClassSlotKind.lecture;
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _roomController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startTime : _endTime;
    final mins = TimetableTime.toMinutes(current) ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: mins ~/ 60, minute: mins % 60),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() {
      if (isStart) {
        _startTime = '$hh:$mm';
      } else {
        _endTime = '$hh:$mm';
      }
      _validationError = null;
    });
  }

  void _submit() {
    final subject = _subjectController.text.trim();
    if (subject.isEmpty) {
      setState(() => _validationError = 'Enter a subject name.');
      return;
    }
    final startMins = TimetableTime.toMinutes(_startTime) ?? 0;
    final endMins = TimetableTime.toMinutes(_endTime) ?? 0;
    if (endMins <= startMins) {
      setState(() => _validationError = 'End time must be after start time.');
      return;
    }

    Navigator.of(context).pop(
      ClassSlotFormResult(
        subject: subject,
        room: _roomController.text.trim(),
        weekday: _weekday,
        startTime: _startTime,
        endTime: _endTime,
        kind: _kind,
        notes: _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, widget.showHandle ? 12 : 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showHandle) _sheetHandle(colors),
            Text(
              isEdit ? 'Edit weekly class' : 'Add weekly class',
              style: textTheme.titleMedium?.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _subjectController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Subject',
                hintText: 'e.g., Operating Systems',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _roomController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Room (optional)',
                hintText: 'e.g., LH-204',
              ),
            ),
            const SizedBox(height: 14),
            Text('Day of week', style: textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final day in _days)
                  Material(
                    color: _weekday == day.iso
                        ? colors.accent
                        : colors.elevated,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _weekday = day.iso),
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _weekday == day.iso
                                ? colors.accent
                                : colors.border,
                          ),
                        ),
                        child: Text(
                          day.label,
                          style: textTheme.labelMedium?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _weekday == day.iso
                                ? colors.onAccent
                                : colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TimePill(
                  label: 'Start $_startTime',
                  onTap: () => _pickTime(isStart: true),
                ),
                _TimePill(
                  label: 'End $_endTime',
                  onTap: () => _pickTime(isStart: false),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Type', style: textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final kind in ClassSlotKind.values)
                  ChoiceChip(
                    label: Text(kind.label),
                    selected: _kind == kind,
                    showCheckmark: false,
                    selectedColor: colors.accentSoft,
                    backgroundColor: colors.elevated,
                    side: BorderSide(
                      color: _kind == kind
                          ? colors.accent.withValues(alpha: 0.35)
                          : colors.border,
                    ),
                    shape: const StadiumBorder(),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: _kind == kind ? colors.accent : colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                alignLabelWithHint: true,
              ),
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 10),
              Text(
                _validationError!,
                style: textTheme.labelMedium?.copyWith(color: colors.danger),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submit,
                  child: Text(isEdit ? 'Save' : 'Add class'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _TaskLinkMode { none, existing, createNew }

class _PersonalBlockForm extends StatefulWidget {
  const _PersonalBlockForm({
    this.existing,
    required this.selectedDateKey,
    required this.availableTasks,
    required this.findConflicts,
    required this.showHandle,
  });

  final PersonalBlock? existing;
  final String selectedDateKey;
  final List<TaskItem> availableTasks;
  final List<ClassSlot> Function(
    String dateKey,
    String startTime,
    String endTime,
  )
  findConflicts;
  final bool showHandle;

  @override
  State<_PersonalBlockForm> createState() => _PersonalBlockFormState();
}

class _PersonalBlockFormState extends State<_PersonalBlockForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late String _dateKey;
  late String _startTime;
  late String _endTime;
  late _TaskLinkMode _linkMode;
  String? _selectedTaskId;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');
    _dateKey = e?.date ?? widget.selectedDateKey;
    _startTime = e?.startTime ?? '14:00';
    _endTime = e?.endTime ?? '15:00';

    if (e?.linkedTaskId != null) {
      _linkMode = _TaskLinkMode.existing;
      _selectedTaskId = e!.linkedTaskId;
    } else {
      _linkMode = _TaskLinkMode.none;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  TaskItem? get _selectedTask {
    final id = _selectedTaskId;
    if (id == null) return null;
    for (final t in widget.availableTasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startTime : _endTime;
    final mins = TimetableTime.toMinutes(current) ?? 14 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: mins ~/ 60, minute: mins % 60),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() {
      if (isStart) {
        _startTime = '$hh:$mm';
      } else {
        _endTime = '$hh:$mm';
      }
      _validationError = null;
    });
  }

  Future<void> _pickDate() async {
    final parts = _dateKey.split('-');
    final initial = parts.length == 3
        ? DateTime(
            int.parse(parts[0]),
            int.parse(parts[1]),
            int.parse(parts[2]),
          )
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Schedule block date',
    );
    if (picked == null || !mounted) return;
    final y = picked.year.toString().padLeft(4, '0');
    final m = picked.month.toString().padLeft(2, '0');
    final d = picked.day.toString().padLeft(2, '0');
    setState(() => _dateKey = '$y-$m-$d');
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _validationError = 'Enter a title for this block.');
      return;
    }
    final startMins = TimetableTime.toMinutes(_startTime) ?? 0;
    final endMins = TimetableTime.toMinutes(_endTime) ?? 0;
    if (endMins <= startMins) {
      setState(() => _validationError = 'End time must be after start time.');
      return;
    }

    final conflicts = widget.findConflicts(_dateKey, _startTime, _endTime);
    var cancelConflicts = const <ClassSlot>[];

    if (conflicts.isNotEmpty) {
      final names = conflicts
          .map(
            (c) =>
                '${c.subject} (${TimetableTime.formatRange(c.startTime, c.endTime)})',
          )
          .join(', ');
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Class conflict'),
          content: Text(
            'This block overlaps with $names on $_dateKey. '
            'Choose another time or cancel that class for this date and schedule your block.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Choose another time'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Cancel class & schedule'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
      cancelConflicts = conflicts;
    }

    final task = _selectedTask;
    Navigator.of(context).pop(
      PersonalBlockFormResult(
        date: _dateKey,
        title: title,
        startTime: _startTime,
        endTime: _endTime,
        notes: _notesController.text.trim(),
        linkedTaskId: _linkMode == _TaskLinkMode.existing
            ? (task?.id ?? _selectedTaskId)
            : null,
        linkedTaskDate: _linkMode == _TaskLinkMode.existing
            ? (task?.date ?? widget.existing?.linkedTaskDate ?? _dateKey)
            : null,
        createLinkedTask: _linkMode == _TaskLinkMode.createNew,
        cancelConflicts: cancelConflicts,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 500),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, widget.showHandle ? 12 : 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showHandle) _sheetHandle(colors),
            Text(
              isEdit ? 'Edit personal block' : 'Schedule personal block',
              style: textTheme.titleMedium?.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g., Deep work on DSA assignment',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TimePill(
                  icon: Icons.calendar_today_outlined,
                  label: _dateKey,
                  onTap: _pickDate,
                ),
                _TimePill(
                  label: 'Start $_startTime',
                  onTap: () => _pickTime(isStart: true),
                ),
                _TimePill(
                  label: 'End $_endTime',
                  onTap: () => _pickTime(isStart: false),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Task link', style: textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Standalone'),
                  selected: _linkMode == _TaskLinkMode.none,
                  showCheckmark: false,
                  selectedColor: colors.accentSoft,
                  backgroundColor: colors.elevated,
                  side: BorderSide(
                    color: _linkMode == _TaskLinkMode.none
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.border,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: (_) => setState(() => _linkMode = _TaskLinkMode.none),
                ),
                if (widget.availableTasks.isNotEmpty)
                  ChoiceChip(
                    label: const Text('Link task'),
                    selected: _linkMode == _TaskLinkMode.existing,
                    showCheckmark: false,
                    selectedColor: colors.accentSoft,
                    backgroundColor: colors.elevated,
                    side: BorderSide(
                      color: _linkMode == _TaskLinkMode.existing
                          ? colors.accent.withValues(alpha: 0.35)
                          : colors.border,
                    ),
                    shape: const StadiumBorder(),
                    onSelected: (_) => setState(() {
                      _linkMode = _TaskLinkMode.existing;
                      _selectedTaskId ??= widget.availableTasks.first.id;
                      if (_titleController.text.trim().isEmpty &&
                          _selectedTask != null) {
                        _titleController.text = _selectedTask!.title;
                      }
                    }),
                  ),
                ChoiceChip(
                  label: const Text('Create new task'),
                  selected: _linkMode == _TaskLinkMode.createNew,
                  showCheckmark: false,
                  selectedColor: colors.accentSoft,
                  backgroundColor: colors.elevated,
                  side: BorderSide(
                    color: _linkMode == _TaskLinkMode.createNew
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.border,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: (_) =>
                      setState(() => _linkMode = _TaskLinkMode.createNew),
                ),
              ],
            ),
            if (_linkMode == _TaskLinkMode.existing &&
                widget.availableTasks.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue:
                    widget.availableTasks.any((t) => t.id == _selectedTaskId)
                    ? _selectedTaskId
                    : widget.availableTasks.first.id,
                dropdownColor: colors.elevated,
                decoration: const InputDecoration(
                  labelText: 'Linked Quire task',
                ),
                items: [
                  for (final task in widget.availableTasks)
                    DropdownMenuItem(
                      value: task.id,
                      child: Text(
                        task.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedTaskId = value;
                    final matched = _selectedTask;
                    if (matched != null &&
                        _titleController.text.trim().isEmpty) {
                      _titleController.text = matched.title;
                    }
                  });
                },
              ),
            ],
            if (_linkMode == _TaskLinkMode.createNew) ...[
              const SizedBox(height: 8),
              Text(
                'A linked task will be added to $_dateKey automatically.',
                style: textTheme.labelMedium?.copyWith(color: colors.accent),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                alignLabelWithHint: true,
              ),
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 10),
              Text(
                _validationError!,
                style: textTheme.labelMedium?.copyWith(color: colors.danger),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submit,
                  child: Text(isEdit ? 'Save' : 'Schedule'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TimePill extends StatelessWidget {
  const _TimePill({
    this.icon = Icons.schedule_rounded,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return ActionChip(
      avatar: Icon(icon, size: 15, color: colors.accent),
      label: Text(label),
      backgroundColor: colors.elevated,
      side: BorderSide(color: colors.border),
      shape: const StadiumBorder(),
      labelStyle: QuireTypography.mono(
        color: colors.textPrimary,
        fontSize: 11.5,
      ),
      onPressed: onTap,
    );
  }
}

Widget _sheetHandle(QuireColors colors) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: colors.border,
          borderRadius: BorderRadius.circular(QuireRadius.pill),
        ),
      ),
    ),
  );
}
