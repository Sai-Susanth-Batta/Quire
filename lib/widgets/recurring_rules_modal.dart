import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/recurring_rule.dart';
import '../providers/recurring_tasks_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import 'recurrence_picker.dart';

/// Opens a compact dialog (desktop) or bottom sheet (mobile) to view, add,
/// and delete recurring task rules stored in `meta/recurring.json`.
Future<void> showRecurringRulesModal(BuildContext context) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => const Dialog(
        insetPadding: EdgeInsets.all(24),
        child: _RecurringRulesContent(showHandle: false),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const SafeArea(
        top: false,
        child: _RecurringRulesContent(showHandle: true),
      ),
    ),
  );
}

class _RecurringRulesContent extends StatefulWidget {
  const _RecurringRulesContent({required this.showHandle});

  final bool showHandle;

  @override
  State<_RecurringRulesContent> createState() => _RecurringRulesContentState();
}

class _RecurringRulesContentState extends State<_RecurringRulesContent> {
  final TextEditingController _titleController = TextEditingController();
  RecurrenceFrequency _frequency = RecurrenceFrequency.daily;
  late List<int> _weekdays;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    final todayWeekday = context
        .read<TodayTasksProvider>()
        .activeLogicalDate
        .weekday;
    _weekdays = <int>[todayWeekday];
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _addRule() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _adding) return;

    setState(() => _adding = true);
    try {
      final recurring = context.read<RecurringTasksProvider>();
      final todayKey = context.read<TodayTasksProvider>().activeDateKey;
      await recurring.createRule(
        title: title,
        frequency: _frequency,
        weekdays: _weekdays,
        startDate: todayKey,
      );
      if (!mounted) return;
      _titleController.clear();
    } finally {
      if (mounted) {
        setState(() => _adding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final recurring = context.watch<RecurringTasksProvider>();
    final rules = recurring.rules;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 490, maxHeight: 620),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, widget.showHandle ? 12 : 22, 22, 22),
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
                Icon(Icons.repeat_rounded, size: 20, color: colors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recurring Tasks', style: textTheme.titleMedium),
                      Text(
                        'auto-added on matching logical days',
                        style: QuireTypography.editorial(
                          color: colors.textMuted,
                          fontSize: 15.5,
                        ),
                      ),
                    ],
                  ),
                ),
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
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _titleController,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addRule(),
                    style: textTheme.bodyLarge?.copyWith(fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: 'New recurring task…',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  RecurrencePicker(
                    frequency: _frequency,
                    weekdays: _weekdays,
                    onFrequencyChanged: (freq) =>
                        setState(() => _frequency = freq),
                    onWeekdaysChanged: (days) =>
                        setState(() => _weekdays = days),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed:
                          _titleController.text.trim().isNotEmpty && !_adding
                          ? _addRule
                          : null,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add rule'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (rules.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  'No recurring rules yet. Add a daily or weekly task above.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
                ),
              )
            else
              for (var i = 0; i < rules.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _RuleRow(
                  rule: rules[i],
                  onDelete: () => recurring.deleteRule(rules[i].id),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule, required this.onDelete});

  final RecurringRule rule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rule.title,
                  style: textTheme.bodyLarge?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(QuireRadius.pill),
                      ),
                      child: Text(
                        rule.humanLabel,
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 11,
                          color: colors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'from ${rule.startDate}',
                      style: QuireTypography.mono(
                        color: colors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete rule',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: colors.danger,
            ),
          ),
        ],
      ),
    );
  }
}
