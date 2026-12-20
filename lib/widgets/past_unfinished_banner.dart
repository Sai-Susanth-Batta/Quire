import 'package:material_ui/material_ui.dart';

import '../models/task_item.dart';
import '../services/logical_date_service.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Compact banner showing unfinished, non-dropped tasks from earlier logical days
/// with inline Move to Today, Pick Date, and Drop actions.
class PastUnfinishedBanner extends StatefulWidget {
  const PastUnfinishedBanner({
    super.key,
    required this.tasks,
    required this.activeDateKey,
    required this.dateService,
    required this.onMoveToToday,
    required this.onPickDate,
    required this.onDrop,
    required this.onTapTask,
  });

  final List<TaskItem> tasks;
  final String activeDateKey;
  final LogicalDateService dateService;
  final ValueChanged<TaskItem> onMoveToToday;
  final ValueChanged<TaskItem> onPickDate;
  final ValueChanged<TaskItem> onDrop;
  final ValueChanged<TaskItem> onTapTask;

  @override
  State<PastUnfinishedBanner> createState() => _PastUnfinishedBannerState();
}

class _PastUnfinishedBannerState extends State<PastUnfinishedBanner> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.warning.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(QuireRadius.card),
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(QuireRadius.card),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Unfinished from earlier',
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(QuireRadius.pill),
                      ),
                      child: Text(
                        '${widget.tasks.length}',
                        style: QuireTypography.mono(
                          color: colors.warning,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  for (var i = 0; i < widget.tasks.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _PastTaskRow(
                      task: widget.tasks[i],
                      activeDateKey: widget.activeDateKey,
                      dateService: widget.dateService,
                      onMoveToToday: () => widget.onMoveToToday(widget.tasks[i]),
                      onPickDate: () => widget.onPickDate(widget.tasks[i]),
                      onDrop: () => widget.onDrop(widget.tasks[i]),
                      onTap: () => widget.onTapTask(widget.tasks[i]),
                    ),
                  ],
                ],
              ),
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }
}

class _PastTaskRow extends StatelessWidget {
  const _PastTaskRow({
    required this.task,
    required this.activeDateKey,
    required this.dateService,
    required this.onMoveToToday,
    required this.onPickDate,
    required this.onDrop,
    required this.onTap,
  });

  final TaskItem task;
  final String activeDateKey;
  final LogicalDateService dateService;
  final VoidCallback onMoveToToday;
  final VoidCallback onPickDate;
  final VoidCallback onDrop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final relativeLabel = dateService.formatRelativeDate(
      task.date,
      activeDateKey,
    );

    return Material(
      color: colors.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final useInlineActions = constraints.maxWidth >= 560;
              final titleBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: textTheme.bodyLarge?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        task.date,
                        style: QuireTypography.mono(
                          color: colors.warning,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '· $relativeLabel',
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 11.5,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              );

              final actions = Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _InlineActionPill(
                    label: 'Move to Today',
                    icon: Icons.today_rounded,
                    foreground: colors.accent,
                    background: colors.accentSoft,
                    borderColor: colors.accent.withValues(alpha: 0.25),
                    onTap: onMoveToToday,
                  ),
                  _InlineActionPill(
                    label: 'Pick Date',
                    icon: Icons.event_outlined,
                    foreground: colors.textPrimary,
                    background: colors.elevated,
                    borderColor: colors.border,
                    onTap: onPickDate,
                  ),
                  _InlineActionPill(
                    label: 'Drop',
                    icon: Icons.archive_outlined,
                    foreground: colors.danger,
                    background: colors.dangerSoft,
                    borderColor: colors.danger.withValues(alpha: 0.2),
                    onTap: onDrop,
                  ),
                ],
              );

              if (useInlineActions) {
                return Row(
                  children: [
                    Expanded(child: titleBlock),
                    const SizedBox(width: 12),
                    actions,
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleBlock,
                  const SizedBox(height: 10),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InlineActionPill extends StatelessWidget {
  const _InlineActionPill({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: foreground),
              const SizedBox(width: 5),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
