import 'package:material_ui/material_ui.dart';

import '../models/recurring_rule.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import 'recurrence_picker.dart';

/// Payload emitted when submitting [QuickAddBar].
@immutable
class QuickAddPayload {
  const QuickAddPayload({
    required this.title,
    this.isDeadline = false,
    this.deadlineTime,
    this.reminderTime,
    this.recurrenceFrequency,
    this.weekdays = const <int>[],
  });

  final String title;
  final bool isDeadline;
  final String? deadlineTime;
  final String? reminderTime;
  final RecurrenceFrequency? recurrenceFrequency;
  final List<int> weekdays;
}

/// Tactile quick-add input card supporting optional deadline and recurrence
/// rule options without cluttering the default calm input bar.
class QuickAddBar extends StatefulWidget {
  const QuickAddBar({
    super.key,
    required this.onSubmit,
    this.hintText = 'Add a task for today…',
    this.defaultWeekday = DateTime.monday,
    this.showDeadlineOption = false,
    this.showRecurrenceOption = false,
  });

  final Future<void> Function(QuickAddPayload payload) onSubmit;
  final String hintText;
  final int defaultWeekday;
  final bool showDeadlineOption;
  final bool showRecurrenceOption;

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _hasText = false;
  bool _isSubmitting = false;
  bool _isDeadline = false;
  String? _deadlineTime;
  String? _reminderTime;
  bool _showRecurrence = false;
  RecurrenceFrequency _frequency = RecurrenceFrequency.daily;
  late List<int> _weekdays;

  @override
  void initState() {
    super.initState();
    _weekdays = <int>[widget.defaultWeekday];
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant QuickAddBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.defaultWeekday != widget.defaultWeekday && !_showRecurrence) {
      _weekdays = <int>[widget.defaultWeekday];
    }
  }

  void _onTextChanged() {
    final next = _controller.text.trim().isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  Future<void> _pickDeadlineTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 17, minute: 0),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _deadlineTime = '$hh:$mm');
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _reminderTime = '$hh:$mm');
  }

  Future<void> _submit() async {
    final title = _controller.text.trim();
    if (title.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      await widget.onSubmit(
        QuickAddPayload(
          title: title,
          isDeadline: _isDeadline,
          deadlineTime: _isDeadline ? _deadlineTime : null,
          reminderTime: _reminderTime,
          recurrenceFrequency: _showRecurrence ? _frequency : null,
          weekdays: _showRecurrence ? List<int>.of(_weekdays) : const <int>[],
        ),
      );
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _isDeadline = false;
        _deadlineTime = null;
        _reminderTime = null;
        _showRecurrence = false;
        _weekdays = <int>[widget.defaultWeekday];
      });
      _focusNode.requestFocus();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showOptionsRow =
        widget.showDeadlineOption || widget.showRecurrenceOption;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.add_rounded,
                size: 20,
                color: _hasText ? colors.accent : colors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: textTheme.bodyLarge?.copyWith(
                      color: colors.textMuted,
                    ),
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: _hasText ? 1.0 : 0.45,
                duration: const Duration(milliseconds: 160),
                child: FilledButton(
                  onPressed: _hasText && !_isSubmitting ? _submit : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    disabledBackgroundColor: colors.elevated,
                    disabledForegroundColor: colors.textMuted,
                  ),
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
          if (showOptionsRow) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (widget.showDeadlineOption)
                    _OptionPill(
                      icon: Icons.flag_outlined,
                      label: 'Deadline',
                      active: _isDeadline,
                      activeColor: colors.warning,
                      activeSoft: colors.warningSoft,
                      onTap: () => setState(() {
                        _isDeadline = !_isDeadline;
                        if (!_isDeadline) _deadlineTime = null;
                      }),
                    ),
                  if (widget.showDeadlineOption && _isDeadline)
                    _OptionPill(
                      icon: Icons.schedule_rounded,
                      label: _deadlineTime ?? 'Add time',
                      active: _deadlineTime != null,
                      activeColor: colors.warning,
                      activeSoft: colors.warningSoft,
                      mono: _deadlineTime != null,
                      onTap: _pickDeadlineTime,
                    ),
                  if (widget.showDeadlineOption)
                    _OptionPill(
                      icon: Icons.notifications_outlined,
                      label: _reminderTime ?? 'Remind',
                      active: _reminderTime != null,
                      activeColor: colors.accent,
                      activeSoft: colors.accentSoft,
                      mono: _reminderTime != null,
                      onTap: _reminderTime != null
                          ? () => setState(() => _reminderTime = null)
                          : _pickReminderTime,
                    ),
                  if (widget.showRecurrenceOption)
                    _OptionPill(
                      icon: Icons.repeat_rounded,
                      label: _showRecurrence ? 'Repeats' : 'Repeat',
                      active: _showRecurrence,
                      activeColor: colors.accent,
                      activeSoft: colors.accentSoft,
                      onTap: () => setState(() {
                        _showRecurrence = !_showRecurrence;
                        if (_showRecurrence && _weekdays.isEmpty) {
                          _weekdays = <int>[widget.defaultWeekday];
                        }
                      }),
                    ),
                ],
              ),
            ),
          ],
          if (widget.showRecurrenceOption && _showRecurrence) ...[
            Divider(color: colors.subtleDivider, height: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 2, 8, 8),
              child: RecurrencePicker(
                frequency: _frequency,
                weekdays: _weekdays,
                onFrequencyChanged: (freq) => setState(() => _frequency = freq),
                onWeekdaysChanged: (days) => setState(() => _weekdays = days),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.activeSoft,
    required this.onTap,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final Color activeSoft;
  final VoidCallback onTap;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Material(
      color: active ? activeSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(
              color: active
                  ? activeColor.withValues(alpha: 0.35)
                  : colors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: active ? activeColor : colors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: mono
                    ? QuireTypography.mono(
                        color: active ? activeColor : colors.textMuted,
                        fontSize: 11,
                      )
                    : Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: active ? activeColor : colors.textMuted,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
