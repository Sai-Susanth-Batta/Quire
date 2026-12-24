import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task_item.dart';
import '../models/timetable.dart';
import '../providers/calendar_provider.dart';
import '../providers/timetable_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../services/local_task_storage.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/timetable_dialogs.dart';

/// Timetable screen with strictly separated **Class** and **Personal** views,
/// date selector + Holiday toggle, single-source-of-truth task linking, and
/// class conflict override / restore flows.
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  Future<List<TaskItem>> _loadLinkableTasks(
    BuildContext context,
    String dateKey,
  ) async {
    final today = context.read<TodayTasksProvider>();
    final taskStorage = context.read<LocalTaskStorage>();
    final byId = <String, TaskItem>{};

    final selectedDateTasks = await taskStorage.loadTasksForDate(dateKey);
    for (final task in selectedDateTasks) {
      if (!task.dropped) byId[task.id] = task;
    }
    for (final task in today.todayTasks) {
      if (!task.dropped) byId.putIfAbsent(task.id, () => task);
    }
    return byId.values.toList();
  }

  Future<TaskItem?> _findLinkedTask(
    BuildContext context,
    PersonalBlock block,
  ) async {
    final taskId = block.linkedTaskId;
    if (taskId == null) return null;

    final today = context.read<TodayTasksProvider>();
    for (final t in today.todayTasks) {
      if (t.id == taskId) return t;
    }

    final calendar = context.read<CalendarProvider>();
    for (final t in calendar.selectedDateTasks) {
      if (t.id == taskId) return t;
    }

    final taskStorage = context.read<LocalTaskStorage>();
    final lookupDate = block.linkedTaskDate ?? block.date;
    final tasks = await taskStorage.loadTasksForDate(lookupDate);
    for (final t in tasks) {
      if (t.id == taskId) return t;
    }
    return null;
  }

  Future<void> _toggleLinkedTaskCompletion(
    BuildContext context,
    PersonalBlock block,
  ) async {
    final task = await _findLinkedTask(context, block);
    if (task == null || !context.mounted) return;

    final today = context.read<TodayTasksProvider>();
    if (task.date == today.activeDateKey) {
      await today.toggleTaskCompleted(task.id);
      return;
    }

    final taskStorage = context.read<LocalTaskStorage>();
    final dateTasks = await taskStorage.loadTasksForDate(task.date);
    final updated = dateTasks
        .map(
          (item) => item.id == task.id
              ? item.copyWith(
                  completed: !item.completed,
                  updatedAt: DateTime.now().toUtc(),
                )
              : item,
        )
        .toList();
    await taskStorage.saveTasksForDate(task.date, updated);
    if (!context.mounted) return;
    await context.read<CalendarProvider>().refresh();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openAddClassSlot(TimetableProvider provider) async {
    final result = await showClassSlotDialog(
      context,
      defaultWeekday: provider.selectedDate.weekday,
    );
    if (result == null) return;
    await provider.addClassSlot(
      subject: result.subject,
      room: result.room,
      weekday: result.weekday,
      startTime: result.startTime,
      endTime: result.endTime,
      kind: result.kind,
      notes: result.notes,
    );
  }

  Future<void> _openEditClassSlot(
    TimetableProvider provider,
    ClassSlot slot,
  ) async {
    final result = await showClassSlotDialog(
      context,
      existing: slot,
      defaultWeekday: slot.weekday,
    );
    if (result == null) return;
    await provider.updateClassSlot(
      slot.copyWith(
        subject: result.subject,
        room: result.room,
        weekday: result.weekday,
        startTime: result.startTime,
        endTime: result.endTime,
        kind: result.kind,
        notes: result.notes,
      ),
    );
  }

  Future<void> _openPersonalBlockEditor(
    BuildContext context,
    TimetableProvider provider, {
    PersonalBlock? existing,
  }) async {
    final available = await _loadLinkableTasks(
      context,
      existing?.date ?? provider.selectedDateKey,
    );
    if (!context.mounted) return;

    final result = await showPersonalBlockDialog(
      context,
      existing: existing,
      selectedDateKey: provider.selectedDateKey,
      availableTasks: available,
      findConflicts: (dateKey, start, end) => provider.findConflictingClasses(
        dateKey: dateKey,
        startTime: start,
        endTime: end,
        ignoreSlotId: existing?.date == dateKey
            ? existing?.replacesClassSlotId
            : null,
      ),
    );
    if (result == null || !context.mounted) return;

    var linkedTaskId = result.linkedTaskId;
    var linkedTaskDate = result.linkedTaskDate;

    // Create a brand new real TaskItem directly when requested.
    if (result.createLinkedTask) {
      final today = context.read<TodayTasksProvider>();
      final calendar = context.read<CalendarProvider>();
      if (result.date == today.activeDateKey) {
        final created = await today.addTask(result.title);
        linkedTaskId = created?.id;
        linkedTaskDate = created?.date;
      } else {
        await calendar.selectDate(result.date);
        final created = await calendar.addTaskForSelectedDate(result.title);
        linkedTaskId = created?.id;
        linkedTaskDate = created?.date;
      }
    } else if (linkedTaskId != null && existing != null) {
      // If block title changed and stays linked to a Today task, mirror it.
      final task = await _findLinkedTask(context, existing);
      if (task != null && task.title != result.title && context.mounted) {
        final today = context.read<TodayTasksProvider>();
        if (task.date == today.activeDateKey) {
          await today.updateTask(
            task,
            title: result.title,
            description: task.description,
          );
        }
      }
    }

    // If an existing overriding block moved to a different time/date, offer to
    // restore its previously cancelled class.
    var replacesSlotId = existing?.replacesClassSlotId;
    var replacesSubject = existing?.replacesSubject;
    if (existing != null &&
        existing.replacesClassSlotId != null &&
        result.cancelConflicts.isEmpty) {
      final moved =
          existing.date != result.date ||
          existing.startTime != result.startTime ||
          existing.endTime != result.endTime;
      if (moved && context.mounted) {
        final restore = await showRestoreClassPrompt(
          context,
          subjectName: existing.replacesSubject ?? 'the cancelled class',
          dateKey: existing.date,
          wasMoved: true,
        );
        if (restore) {
          await provider.restoreClassForDate(
            dateKey: existing.date,
            classSlotId: existing.replacesClassSlotId!,
          );
          replacesSlotId = null;
          replacesSubject = null;
        }
      }
    }

    await provider.upsertPersonalBlock(
      existingId: existing?.id,
      date: result.date,
      title: result.title,
      startTime: result.startTime,
      endTime: result.endTime,
      notes: result.notes,
      linkedTaskId: linkedTaskId,
      linkedTaskDate: linkedTaskDate,
      replacesClassSlotId: replacesSlotId,
      replacesSubject: replacesSubject,
      cancelClasses: result.cancelConflicts,
    );

    if (result.date != provider.selectedDateKey) {
      provider.selectDate(result.date);
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _deletePersonalBlock(
    BuildContext context,
    TimetableProvider provider,
    PersonalBlock block,
  ) async {
    var restore = false;
    if (block.replacesClassSlotId != null) {
      restore = await showRestoreClassPrompt(
        context,
        subjectName: block.replacesSubject ?? 'the cancelled class',
        dateKey: block.date,
        wasMoved: false,
      );
    }
    await provider.deletePersonalBlock(
      block.id,
      restoreOverriddenClass: restore,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return Consumer2<TimetableProvider, TodayTasksProvider>(
      builder: (context, provider, today, _) {
        final dateKey = provider.selectedDateKey;
        final isHoliday = provider.isHoliday(dateKey);
        final isToday = dateKey == provider.activeLogicalDateKey;
        final classSlots = provider.classSlotsForDate(dateKey);
        final personalBlocks = provider.personalBlocksForDate(dateKey);

        return ListView(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 36 : 20,
            isDesktop ? 42 : 16,
            isDesktop ? 36 : 20,
            isDesktop ? 56 : 116,
          ),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              runSpacing: 12,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text('Timetable', style: textTheme.headlineLarge),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        'daily rhythm',
                        style: QuireTypography.editorial(
                          color: colors.textMuted,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ],
                ),
                _TimetableModeToggle(
                  mode: provider.viewMode,
                  onChanged: provider.setViewMode,
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Date Selector + Holiday Toggle Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.card),
                border: Border.all(color: colors.border),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Previous day',
                        visualDensity: VisualDensity.compact,
                        onPressed: provider.goPreviousDay,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: colors.textMuted,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.dateService.formatHeaderLabel(dateKey),
                            style: textTheme.titleSmall?.copyWith(fontSize: 14),
                          ),
                          Text(
                            isToday ? '$dateKey · Today' : dateKey,
                            style: QuireTypography.mono(
                              color: isToday ? colors.accent : colors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        visualDensity: VisualDensity.compact,
                        onPressed: provider.goNextDay,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!isToday)
                        OutlinedButton(
                          onPressed: provider.jumpToToday,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: const Text('Today'),
                        ),
                      FilterChip(
                        selected: isHoliday,
                        avatar: Icon(
                          Icons.beach_access_outlined,
                          size: 15,
                          color: isHoliday ? colors.warning : colors.textMuted,
                        ),
                        label: const Text('Holiday'),
                        selectedColor: colors.warningSoft,
                        backgroundColor: colors.elevated,
                        side: BorderSide(
                          color: isHoliday
                              ? colors.warning.withValues(alpha: 0.4)
                              : colors.border,
                        ),
                        shape: const StadiumBorder(),
                        showCheckmark: false,
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: isHoliday ? colors.warning : colors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => provider.toggleHoliday(dateKey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                decoration: BoxDecoration(
                  color: colors.dangerSoft,
                  borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                  border: Border.all(
                    color: colors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: colors.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        provider.errorMessage!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: provider.clearError,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            if (provider.viewMode == TimetableViewMode.classView)
              ..._buildClassSection(
                context,
                provider,
                dateKey: dateKey,
                isHoliday: isHoliday,
                slots: classSlots,
              )
            else
              ..._buildPersonalSection(
                context,
                provider,
                today,
                blocks: personalBlocks,
              ),
          ],
        );
      },
    );
  }

  List<Widget> _buildClassSection(
    BuildContext context,
    TimetableProvider provider, {
    required String dateKey,
    required bool isHoliday,
    required List<ClassSlot> slots,
  }) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return [
      Row(
        children: [
          Expanded(
            child: Text('Weekly classes', style: textTheme.titleMedium),
          ),
          FilledButton.icon(
            onPressed: () => _openAddClassSlot(provider),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add class'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (isHoliday)
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colors.warningSoft,
            borderRadius: BorderRadius.circular(QuireRadius.card),
            border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.beach_access_outlined,
                size: 22,
                color: colors.warning,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Holiday for $dateKey',
                      style: textTheme.titleSmall?.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      slots.isEmpty
                          ? 'Recurring classes are paused for this date.'
                          : '${slots.length} recurring class${slots.length == 1 ? '' : 'es'} paused for today — your weekly schedule stays intact.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        )
      else if (slots.isEmpty)
        _EmptyStateCard(
          icon: Icons.school_outlined,
          title: 'No classes scheduled',
          subtitle:
              'Add your recurring weekly lecture and lab slots for this weekday.',
        )
      else
        for (var i = 0; i < slots.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ClassSlotCard(
            slot: slots[i],
            classOverride: provider.overrideFor(dateKey, slots[i].id),
            onEdit: () => _openEditClassSlot(provider, slots[i]),
            onDelete: () => provider.deleteClassSlot(slots[i].id),
            onCancelToday: () => provider.cancelClassForDate(
              dateKey: dateKey,
              classSlotId: slots[i].id,
              reason: 'Cancelled',
            ),
            onRestoreToday: () => provider.restoreClassForDate(
              dateKey: dateKey,
              classSlotId: slots[i].id,
            ),
          ),
        ],
    ];
  }

  List<Widget> _buildPersonalSection(
    BuildContext context,
    TimetableProvider provider,
    TodayTasksProvider today, {
    required List<PersonalBlock> blocks,
  }) {
    final textTheme = Theme.of(context).textTheme;

    return [
      Row(
        children: [
          Expanded(
            child: Text('Personal blocks', style: textTheme.titleMedium),
          ),
          FilledButton.icon(
            onPressed: () => _openPersonalBlockEditor(context, provider),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add block'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (blocks.isEmpty)
        const _EmptyStateCard(
          icon: Icons.event_note_outlined,
          title: 'No personal blocks yet',
          subtitle:
              'Time-box your day and link existing Quire tasks directly into blocks.',
        )
      else
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          FutureBuilder<TaskItem?>(
            future: _findLinkedTask(context, blocks[i]),
            builder: (context, snapshot) => _PersonalBlockCard(
              block: blocks[i],
              linkedTask: snapshot.data,
              onToggleTask: blocks[i].linkedTaskId != null
                  ? () => _toggleLinkedTaskCompletion(context, blocks[i])
                  : null,
              onEdit: () => _openPersonalBlockEditor(
                context,
                provider,
                existing: blocks[i],
              ),
              onDelete: () => _deletePersonalBlock(
                context,
                provider,
                blocks[i],
              ),
            ),
          ),
        ],
    ];
  }
}

class _TimetableModeToggle extends StatelessWidget {
  const _TimetableModeToggle({required this.mode, required this.onChanged});

  final TimetableViewMode mode;
  final ValueChanged<TimetableViewMode> onChanged;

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
            label: 'Class',
            selected: mode == TimetableViewMode.classView,
            onTap: () => onChanged(TimetableViewMode.classView),
          ),
          _ModeSegment(
            label: 'Personal',
            selected: mode == TimetableViewMode.personalView,
            onTap: () => onChanged(TimetableViewMode.personalView),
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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

class _ClassSlotCard extends StatelessWidget {
  const _ClassSlotCard({
    required this.slot,
    required this.classOverride,
    required this.onEdit,
    required this.onDelete,
    required this.onCancelToday,
    required this.onRestoreToday,
  });

  final ClassSlot slot;
  final ClassOverride? classOverride;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCancelToday;
  final VoidCallback onRestoreToday;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final cancelled = classOverride != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 8, 13),
      decoration: BoxDecoration(
        color: cancelled ? colors.surface.withValues(alpha: 0.6) : colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(
          color: cancelled ? colors.subtleDivider : colors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: cancelled ? colors.elevated : colors.accentSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              children: [
                Text(
                  slot.startTime,
                  style: QuireTypography.mono(
                    color: cancelled ? colors.textMuted : colors.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  slot.endTime,
                  style: QuireTypography.mono(
                    color: colors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.subject,
                  style: textTheme.titleMedium?.copyWith(
                    color: cancelled ? colors.textMuted : colors.textPrimary,
                    decoration: cancelled
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _TagPill(
                      label: slot.kind.label,
                      foreground: colors.textMuted,
                      background: colors.elevated,
                    ),
                    if (slot.room.isNotEmpty)
                      _TagPill(
                        label: slot.room,
                        foreground: colors.textMuted,
                        background: colors.elevated,
                        mono: true,
                      ),
                    if (cancelled)
                      _TagPill(
                        label: classOverride!.reason.isNotEmpty
                            ? 'Cancelled · ${classOverride!.reason}'
                            : 'Cancelled today',
                        foreground: colors.danger,
                        background: colors.dangerSoft,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (cancelled)
            TextButton(
              onPressed: onRestoreToday,
              child: const Text('Restore'),
            ),
          PopupMenuButton<String>(
            tooltip: 'Class options',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 18,
              color: colors.textMuted,
            ),
            color: colors.elevated,
            onSelected: (value) {
              switch (value) {
                case 'cancel_today':
                  onCancelToday();
                case 'restore_today':
                  onRestoreToday();
                case 'edit':
                  onEdit();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (context) => [
              if (!cancelled)
                const PopupMenuItem(
                  value: 'cancel_today',
                  child: Text('Cancel for this date'),
                )
              else
                const PopupMenuItem(
                  value: 'restore_today',
                  child: Text('Restore for this date'),
                ),
              const PopupMenuItem(value: 'edit', child: Text('Edit weekly')),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Delete weekly slot',
                  style: TextStyle(color: colors.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PersonalBlockCard extends StatelessWidget {
  const _PersonalBlockCard({
    required this.block,
    required this.linkedTask,
    required this.onToggleTask,
    required this.onEdit,
    required this.onDelete,
  });

  final PersonalBlock block;
  final TaskItem? linkedTask;
  final VoidCallback? onToggleTask;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final completed = linkedTask?.completed ?? false;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 8, 13),
      decoration: BoxDecoration(
        color: completed ? colors.surface.withValues(alpha: 0.65) : colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(
          color: completed ? colors.subtleDivider : colors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: colors.elevated,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              children: [
                Text(
                  block.startTime,
                  style: QuireTypography.mono(
                    color: colors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  block.endTime,
                  style: QuireTypography.mono(
                    color: colors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (onToggleTask != null) ...[
            GestureDetector(
              onTap: onToggleTask,
              child: Padding(
                padding: const EdgeInsets.only(top: 2, right: 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    color: completed ? colors.accent : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: completed
                          ? colors.accent
                          : colors.textMuted.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                  ),
                  child: completed
                      ? Icon(
                          Icons.check_rounded,
                          size: 13.5,
                          color: colors.onAccent,
                        )
                      : null,
                ),
              ),
            ),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  linkedTask?.title ?? block.title,
                  style: textTheme.titleMedium?.copyWith(
                    color: completed ? colors.textMuted : colors.textPrimary,
                    decoration: completed
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (block.replacesSubject != null)
                      _TagPill(
                        label: 'Replaces ${block.replacesSubject}',
                        foreground: colors.warning,
                        background: colors.warningSoft,
                      ),
                    if (block.linkedTaskId != null)
                      _TagPill(
                        label: completed ? 'Task done' : 'Linked task',
                        foreground: colors.accent,
                        background: colors.accentSoft,
                      ),
                  ],
                ),
                if (block.notes.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    block.notes,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      fontSize: 12.5,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Block options',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 18,
              color: colors.textMuted,
            ),
            color: colors.elevated,
            onSelected: (value) {
              if (value == 'edit') {
                onEdit();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Delete block',
                  style: TextStyle(color: colors.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
    required this.label,
    required this.foreground,
    required this.background,
    this.mono = false,
  });

  final String label;
  final Color foreground;
  final Color background;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
      ),
      child: Text(
        label,
        style: mono
            ? QuireTypography.mono(color: foreground, fontSize: 10.5)
            : Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.subtleDivider),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: colors.textMuted),
          const SizedBox(height: 10),
          Text(
            title,
            style: QuireTypography.editorial(
              color: colors.textPrimary,
              fontSize: 25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
