import 'package:material_ui/material_ui.dart';

import '../models/task_item.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Checkable squircle task row for the Today task list.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
  });

  final TaskItem task;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasDescription = task.description.trim().isNotEmpty;

    return Material(
      color: task.completed ? colors.surface.withValues(alpha: 0.65) : colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
            border: Border.all(
              color: task.completed ? colors.subtleDivider : colors.border,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _TaskCheckbox(
                completed: task.completed,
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
                        color: task.completed
                            ? colors.textMuted
                            : colors.textPrimary,
                        decoration: task.completed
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
                            alpha: task.completed ? 0.65 : 0.9,
                          ),
                        ),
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

class _TaskCheckbox extends StatelessWidget {
  const _TaskCheckbox({
    required this.completed,
    required this.onTap,
  });

  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: completed ? colors.accent : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: completed
                  ? colors.accent
                  : colors.textMuted.withValues(alpha: 0.55),
              width: 1.6,
            ),
          ),
          child: completed
              ? Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: colors.onAccent,
                )
              : null,
        ),
      ),
    );
  }
}
