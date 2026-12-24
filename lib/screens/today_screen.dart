import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/recurring_rule.dart';
import '../models/task_item.dart';
import '../providers/recurring_tasks_provider.dart';
import '../providers/timetable_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/past_unfinished_banner.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/recurring_rules_modal.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_modal.dart';
import '../widgets/today_glance_card.dart';

/// Home screen displaying the active 4:00 AM logical day, Past Unfinished Tasks
/// banner, quick-add input (with deadline & recurrence options), and task list.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  Future<void> _handleQuickAdd(
    BuildContext context,
    TodayTasksProvider today,
    RecurringTasksProvider recurring,
    QuickAddPayload payload,
  ) async {
    String? linkedRuleId;
    if (payload.recurrenceFrequency != null) {
      final rule = await recurring.createRule(
        title: payload.title,
        frequency: payload.recurrenceFrequency!,
        weekdays: payload.weekdays,
        startDate: today.activeDateKey,
      );
      linkedRuleId = rule?.id;
      // Creating a rule triggers auto-population into Today via callback;
      // skip manual addTask when a rule was successfully created so we never
      // duplicate the task (unless user also marked it as a deadline).
      if (rule != null && !payload.isDeadline) {
        if (context.mounted) {
          _showFeedback(context, 'Added · repeats ${rule.humanLabel}');
        }
        return;
      }
      if (rule != null && (payload.isDeadline || payload.reminderTime != null)) {
        // Patch the newly populated task with deadline/reminder metadata.
        await Future<void>.delayed(Duration.zero);
        final match = today.todayTasks
            .where((t) => t.recurringRuleId == rule.id)
            .firstOrNull;
        if (match != null) {
          await today.updateTask(
            match,
            title: match.title,
            description: match.description,
            isDeadline: payload.isDeadline,
            deadlineTime: payload.deadlineTime,
            reminderTime: payload.reminderTime,
          );
          if (context.mounted) {
            _showFeedback(context, 'Added · repeats ${rule.humanLabel}');
          }
          return;
        }
      }
    }

    await today.addTask(
      payload.title,
      isDeadline: payload.isDeadline,
      deadlineTime: payload.deadlineTime,
      reminderTime: payload.reminderTime,
      recurringRuleId: linkedRuleId,
    );
  }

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
    TodayTasksProvider today,
    RecurringTasksProvider recurring,
    TaskItem task, {
    required bool isActiveDay,
  }) {
    final existingRule = recurring.ruleById(task.recurringRuleId);
    final taskDate = today.dateService.parseKey(task.date);

    return showTaskDetailModal(
      context,
      task: task,
      isActiveOrFuture: isActiveDay,
      taskDate: taskDate,
      linkedRule: existingRule,
      onToggleCompleted: isActiveDay
          ? () => today.toggleTaskCompleted(task.id)
          : null,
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
            // Mark today as linked on the existing task right away so the
            // rule doesn't create a duplicate copy on Today.
            await today.updateTask(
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
            return;
          }
        }

        await today.updateTask(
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
      onRemove: isActiveDay ? () => today.removeTodayTask(task.id) : null,
      onDrop: !isActiveDay ? () => today.dropTask(task) : null,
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

    return Consumer2<TodayTasksProvider, RecurringTasksProvider>(
      builder: (context, provider, recurring, _) {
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
              recurringCount: recurring.rules.length,
              onOpenRecurring: () => showRecurringRulesModal(context),
            ),
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 16),
              _ErrorBanner(
                message: provider.errorMessage!,
                onDismiss: provider.clearError,
              ),
            ],
            const SizedBox(height: 18),
            const TodayGlanceCard(),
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
                  recurring,
                  task,
                  isActiveDay: false,
                ),
              ),
            ],
            const SizedBox(height: 20),
            QuickAddBar(
              defaultWeekday: provider.activeLogicalDate.weekday,
              showDeadlineOption: true,
              showRecurrenceOption: true,
              onSubmit: (payload) =>
                  _handleQuickAdd(context, provider, recurring, payload),
            ),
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
                  recurrenceLabel: _ruleLabel(recurring, activeTasks[i]),
                  onToggle: () =>
                      provider.toggleTaskCompleted(activeTasks[i].id),
                  onTap: () => _openTaskModal(
                    context,
                    provider,
                    recurring,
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
                    recurrenceLabel: _ruleLabel(recurring, completedTasks[i]),
                    onToggle: () =>
                        provider.toggleTaskCompleted(completedTasks[i].id),
                    onTap: () => _openTaskModal(
                      context,
                      provider,
                      recurring,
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

  String? _ruleLabel(RecurringTasksProvider recurring, TaskItem task) {
    final RecurringRule? rule = recurring.ruleById(task.recurringRuleId);
    return rule?.humanLabel;
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.headerDateLabel,
    required this.dateKey,
    required this.isBeforeResetWindow,
    required this.completedCount,
    required this.totalCount,
    required this.recurringCount,
    required this.onOpenRecurring,
  });

  final String headerDateLabel;
  final String dateKey;
  final bool isBeforeResetWindow;
  final int completedCount;
  final int totalCount;
  final int recurringCount;
  final VoidCallback onOpenRecurring;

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
            Material(
              color: recurringCount > 0 ? colors.accentSoft : colors.surface,
              borderRadius: BorderRadius.circular(QuireRadius.pill),
              child: InkWell(
                onTap: onOpenRecurring,
                borderRadius: BorderRadius.circular(QuireRadius.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                    border: Border.all(
                      color: recurringCount > 0
                          ? colors.accent.withValues(alpha: 0.25)
                          : colors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.repeat_rounded,
                        size: 13,
                        color: recurringCount > 0
                            ? colors.accent
                            : colors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        recurringCount > 0
                            ? 'Repeats ($recurringCount)'
                            : 'Repeats',
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: recurringCount > 0
                              ? colors.accent
                              : colors.textMuted,
                        ),
                      ),
                    ],
                  ),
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
