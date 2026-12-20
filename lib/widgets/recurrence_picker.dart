import 'package:material_ui/material_ui.dart';

import '../models/recurring_rule.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Compact daily/weekly recurrence picker matching Quire's pill geometry.
class RecurrencePicker extends StatelessWidget {
  const RecurrencePicker({
    super.key,
    required this.frequency,
    required this.weekdays,
    required this.onFrequencyChanged,
    required this.onWeekdaysChanged,
  });

  final RecurrenceFrequency frequency;
  final List<int> weekdays;
  final ValueChanged<RecurrenceFrequency> onFrequencyChanged;
  final ValueChanged<List<int>> onWeekdaysChanged;

  static const List<({int iso, String label, String tooltip})> _days = [
    (iso: DateTime.monday, label: 'M', tooltip: 'Monday'),
    (iso: DateTime.tuesday, label: 'T', tooltip: 'Tuesday'),
    (iso: DateTime.wednesday, label: 'W', tooltip: 'Wednesday'),
    (iso: DateTime.thursday, label: 'T', tooltip: 'Thursday'),
    (iso: DateTime.friday, label: 'F', tooltip: 'Friday'),
    (iso: DateTime.saturday, label: 'S', tooltip: 'Saturday'),
    (iso: DateTime.sunday, label: 'S', tooltip: 'Sunday'),
  ];

  void _toggleDay(int isoDay) {
    final next = List<int>.of(weekdays);
    if (next.contains(isoDay)) {
      if (next.length == 1) return; // Always keep at least one weekday selected.
      next.remove(isoDay);
    } else {
      next.add(isoDay);
      next.sort();
    }
    onWeekdaysChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _FreqPill(
              label: 'Daily',
              selected: frequency == RecurrenceFrequency.daily,
              onTap: () => onFrequencyChanged(RecurrenceFrequency.daily),
            ),
            const SizedBox(width: 8),
            _FreqPill(
              label: 'Weekly',
              selected: frequency == RecurrenceFrequency.weekly,
              onTap: () => onFrequencyChanged(RecurrenceFrequency.weekly),
            ),
          ],
        ),
        if (frequency == RecurrenceFrequency.weekly) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final day in _days)
                Tooltip(
                  message: day.tooltip,
                  child: Material(
                    color: weekdays.contains(day.iso)
                        ? colors.accent
                        : colors.elevated,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _toggleDay(day.iso),
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: weekdays.contains(day.iso)
                                ? colors.accent
                                : colors.border,
                          ),
                        ),
                        child: Text(
                          day.label,
                          style: textTheme.labelMedium?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: weekdays.contains(day.iso)
                                ? colors.onAccent
                                : colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _FreqPill extends StatelessWidget {
  const _FreqPill({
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
      color: selected ? colors.accentSoft : colors.elevated,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(
              color: selected
                  ? colors.accent.withValues(alpha: 0.35)
                  : colors.border,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? colors.accent : colors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
