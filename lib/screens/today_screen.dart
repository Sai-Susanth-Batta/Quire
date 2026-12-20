import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task_item.dart';
import '../providers/today_tasks_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/past_unfinished_banner.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_modal.dart';

/// Home screen displaying the active 4:00 AM logical day, Past Unfinished Tasks
/// banner, quick-add input, and checkable task list.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  Future<void> _handlePickDate(
    BuildContext context,
    TodayTasksProvider provider,
    TaskItem task,
  ) async {
    final activeDate = provider.activeLogicalDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: activeDate.add(const Duration(days: 1)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Reschedule task',
    );
    if (picked == null || !context.mounted) return;

    final targetKey = provider.dateService.formatKey(picked);
    await provider.rescheduleTask(task, picked);
    if (!context.mounted || provider.errorMessage != null) return;

    _showFeedback(context, 'Scheduled for $targetKey');
  }

  Future<void> _handleMoveToToday(
    BuildContext context,
    TodayTasksProvider provider,
    TaskItem task,
  ) async {
    await provider.moveToToday(task);
    if (!context.mounted || provider.errorMessage != null) return;
    _showFeedback(context, 'Moved to today');
  }

  Future<void> _handleDrop(
    BuildContext context,
    TodayTasksProvider provider,
    TaskItem task,
  ) async {
    await provider.dropTask(task);
    if (!context.mounted || provider.errorMessage != null) return;
    _showFeedback(context, 'Dropped · kept on ${task.date}');
  }

  Future<void> _openTaskModal(
    BuildContext context,
    TodayTasksProvider provider,
    TaskItem task, {
    required bool isActiveDay,
  }) {
    return showTaskDetailModal(
      context,
      task: task,
      isActiveDay: isActiveDay,
      onToggleCompleted: isActiveDay
          ? () => provider.toggleTaskCompleted(task.id)
          : null,
      onSave: (title, description) => provider.updateTask(
        task,
        title: title,
        description: description,
      ),
      onRemove: isActiveDay ? () => provider.removeTodayTask(task.id) : null,
    );
  }

  void _showFeedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return Consumer<TodayTasksProvider>(
      builder: (context, provider, _) {
        final dateKey = provider.activeDateKey;
        final headerDateLabel = provider.dateService.formatHeaderLabel(dateKey);
        final todayTasks = provider.todayTasks;
        final activeTasks = todayTasks
            .where((task) => !task.completed)
            .toList();
        final completedTasks = todayTasks
            .where((task) => task.completed)
            .toList();
        final pastTasks = provider.pastUnfinishedTasks;

        return ListView(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 36 : 20,
            isDesktop ? 42 : 16,
            isDesktop ? 36 : 20,
            isDesktop ? 56 : 116,
          ),
          children: [
            _TodayHeader(
              headerDateLabel: headerDateLabel,
              dateKey: dateKey,
              isBeforeResetWindow: provider.isBeforeResetWindow,
              completedCount: provider.completedCount,
              totalCount: todayTasks.length,
            ),
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 16),
              _ErrorBanner(
                message: provider.errorMessage!,
                onDismiss: provider.clearError,
              ),
            ],
            if (pastTasks.isNotEmpty) ...[
              const SizedBox(height: 20),
              PastUnfinishedBanner(
                tasks: pastTasks,
                activeDateKey: dateKey,
                dateService: provider.dateService,
                onMoveToToday: (task) =>
                    _handleMoveToToday(context, provider, task),
                onPickDate: (task) => _handlePickDate(context, provider, task),
                onDrop: (task) => _handleDrop(context, provider, task),
                onTapTask: (task) => _openTaskModal(
                  context,
                  provider,
                  task,
                  isActiveDay: false,
                ),
              ),
            ],
            const SizedBox(height: 20),
            QuickAddBar(onAddTask: provider.addTask),
            const SizedBox(height: 22),
            if (provider.isLoading && todayTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accent,
                    ),
                  ),
                ),
              )
            else if (todayTasks.isEmpty)
              const _EmptyTodayState()
            else ...[
              for (var i = 0; i < activeTasks.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                TaskCard(
                  task: activeTasks[i],
                  onToggle: () =>
                      provider.toggleTaskCompleted(activeTasks[i].id),
                  onTap: () => _openTaskModal(
                    context,
                    provider,
                    activeTasks[i],
                    isActiveDay: true,
                  ),
                ),
              ],
              if (completedTasks.isNotEmpty) ...[
                if (activeTasks.isNotEmpty) const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      Text(
                        'Completed',
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${completedTasks.length}',
                        style: QuireTypography.mono(
                          color: colors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Divider(
                          color: colors.subtleDivider,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < completedTasks.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  TaskCard(
                    task: completedTasks[i],
                    onToggle: () =>
                        provider.toggleTaskCompleted(completedTasks[i].id),
                    onTap: () => _openTaskModal(
                      context,
                      provider,
                      completedTasks[i],
                      isActiveDay: true,
                    ),
                  ),
                ],
              ],
            ],
          ],
        );
      },
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.headerDateLabel,
    required this.dateKey,
    required this.isBeforeResetWindow,
    required this.completedCount,
    required this.totalCount,
  });

  final String headerDateLabel;
  final String dateKey;
  final bool isBeforeResetWindow;
  final int completedCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('Today', style: textTheme.headlineLarge),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                'quiet focus',
                style: QuireTypography.editorial(
                  color: colors.textMuted,
                  fontSize: 22,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              headerDateLabel,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.pill),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                dateKey,
                style: QuireTypography.mono(
                  color: colors.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ),
            if (isBeforeResetWindow)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(QuireRadius.pill),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'resets 04:00',
                  style: QuireTypography.mono(
                    color: colors.accent,
                    fontSize: 11,
                  ),
                ),
              ),
            if (totalCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: completedCount == totalCount
                      ? colors.accentSoft
                      : colors.surface,
                  borderRadius: BorderRadius.circular(QuireRadius.pill),
                  border: Border.all(
                    color: completedCount == totalCount
                        ? colors.accent.withValues(alpha: 0.25)
                        : colors.border,
                  ),
                ),
                child: Text(
                  '$completedCount/$totalCount done',
                  style: QuireTypography.mono(
                    color: completedCount == totalCount
                        ? colors.accent
                        : colors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _EmptyTodayState extends StatelessWidget {
  const _EmptyTodayState();

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.subtleDivider),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              size: 20,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'A clear canvas for today',
            style: QuireTypography.editorial(
              color: colors.textPrimary,
              fontSize: 25,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add a task above whenever something deserves your attention.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        border: Border.all(color: colors.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: colors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 17, color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
