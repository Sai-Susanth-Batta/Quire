import 'package:material_ui/material_ui.dart';

import '../models/task_item.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Checkable squircle task row for Today and Calendar task lists.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
    this.recurrenceLabel,
  });

  final TaskItem task;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final String? recurrenceLabel;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasDescription = task.description.trim().isNotEmpty;
    final isRecurring = task.recurringRuleId != null;
    final hasReminder =
        task.reminderTime != null && task.reminderTime!.isNotEmpty;
    final showMetaRow =
        task.isDeadline || isRecurring || hasReminder || task.dropped;

    return Material(
      color: task.completed || task.dropped
          ? colors.surface.withValues(alpha: 0.65)
          : colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
            border: Border.all(
              color: task.isDeadline && !task.completed && !task.dropped
                  ? colors.warning.withValues(alpha: 0.35)
                  : (task.completed || task.dropped
                        ? colors.subtleDivider
                        : colors.border),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _TaskCheckbox(
                completed: task.completed,
                dropped: task.dropped,
                onTap: onToggle,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: (textTheme.bodyLarge ?? const TextStyle()).copyWith(
                        color: task.completed || task.dropped
                            ? colors.textMuted
                            : colors.textPrimary,
                        decoration: task.completed || task.dropped
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        decorationColor: colors.textMuted,
                      ),
                      child: Text(task.title),
                    ),
                    if (hasDescription) ...[
                      const SizedBox(height: 3),
                      Text(
                        task.description.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontSize: 12.5,
                          color: colors.textMuted.withValues(
                            alpha: task.completed || task.dropped ? 0.6 : 0.9,
                          ),
                        ),
                      ),
                    ],
                    if (showMetaRow) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (task.isDeadline)
                            _MetaPill(
                              icon: Icons.flag_outlined,
                              label: task.deadlineTime != null
                                  ? 'Deadline ${task.deadlineTime}'
                                  : 'Deadline',
                              foreground: colors.warning,
                              background: colors.warningSoft,
                              mono: task.deadlineTime != null,
                            ),
                          if (hasReminder)
                            _MetaPill(
                              icon: Icons.notifications_outlined,
                              label: task.reminderTime!,
                              foreground: colors.accent,
                              background: colors.accentSoft,
                              mono: true,
                            ),
                          if (isRecurring)
                            _MetaPill(
                              icon: Icons.repeat_rounded,
                              label: recurrenceLabel ?? 'Recurring',
                              foreground: colors.accent,
                              background: colors.accentSoft,
                            ),
                          if (task.dropped)
                            _MetaPill(
                              icon: Icons.archive_outlined,
                              label: 'Dropped',
                              foreground: colors.danger,
                              background: colors.dangerSoft,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (hasDescription) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.notes_rounded,
                  size: 16,
                  color: colors.textMuted.withValues(alpha: 0.7),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: mono
                ? QuireTypography.mono(
                    color: foreground,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  )
                : Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
          ),
        ],
      ),
    );
  }
}

class _TaskCheckbox extends StatelessWidget {
  const _TaskCheckbox({
    required this.completed,
    required this.dropped,
    required this.onTap,
  });

  final bool completed;
  final bool dropped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: dropped ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: completed
                ? colors.accent
                : (dropped ? colors.elevated : Colors.transparent),
            shape: BoxShape.circle,
            border: Border.all(
              color: completed
                  ? colors.accent
                  : (dropped
                        ? colors.border
                        : colors.textMuted.withValues(alpha: 0.55)),
              width: 1.6,
            ),
          ),
          child: completed
              ? Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: colors.onAccent,
                )
              : (dropped
                    ? Icon(
                        Icons.remove_rounded,
                        size: 13,
                        color: colors.textMuted,
                      )
                    : null),
        ),
      ),
    );
  }
}
