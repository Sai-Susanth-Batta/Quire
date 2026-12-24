import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../providers/timetable_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Compact glance card on Today showing the current/next class, next scheduled
/// personal block, or next uncompleted task. Tapping navigates to Timetable.
class TodayGlanceCard extends StatelessWidget {
  const TodayGlanceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final timetable = context.watch<TimetableProvider>();
    final today = context.watch<TodayTasksProvider>();

    final glance = timetable.glanceForNow();
    final fallbackTask = today.todayTasks
        .where((task) => !task.completed)
        .firstOrNull;

    if (glance == null && fallbackTask == null) {
      return const SizedBox.shrink();
    }

    final isLive = glance?.isLive ?? false;
    final badge = glance?.badge ?? 'Up next';
    final title = glance?.title ?? fallbackTask!.title;
    final subtitle =
        glance?.subtitle ??
        (fallbackTask!.isDeadline && fallbackTask.deadlineTime != null
            ? 'Deadline · ${fallbackTask.deadlineTime}'
            : 'Next open task on Today');
    final timeRange = glance?.timeRange;

    return Material(
      color: isLive ? colors.accentSoft : colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.card),
      child: InkWell(
        onTap: () {
          if (glance != null) {
            timetable.setViewMode(
              glance.isClass
                  ? TimetableViewMode.classView
                  : TimetableViewMode.personalView,
            );
          }
          context.read<NavigationProvider>().selectTab(QuireTab.timetable);
        },
        borderRadius: BorderRadius.circular(QuireRadius.card),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.card),
            border: Border.all(
              color: isLive
                  ? colors.accent.withValues(alpha: 0.35)
                  : colors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isLive ? colors.accent : colors.elevated,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  glance?.isClass == true
                      ? Icons.school_outlined
                      : Icons.schedule_rounded,
                  size: 18,
                  color: isLive ? colors.onAccent : colors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (isLive) ...[
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Text(
                          badge,
                          style: textTheme.labelMedium?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isLive ? colors.accent : colors.textMuted,
                          ),
                        ),
                        if (timeRange != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            timeRange,
                            style: QuireTypography.mono(
                              color: isLive ? colors.accent : colors.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
