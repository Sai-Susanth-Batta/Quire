import 'package:material_ui/material_ui.dart';

import '../models/task_item.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Opens a compact floating modal (desktop) or bottom sheet (mobile) to view
/// and edit a task's title and plain-text description.
Future<void> showTaskDetailModal(
  BuildContext context, {
  required TaskItem task,
  required bool isActiveDay,
  required Future<void> Function(String title, String description) onSave,
  VoidCallback? onToggleCompleted,
  Future<void> Function()? onRemove,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;

  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _TaskDetailContent(
          task: task,
          isActiveDay: isActiveDay,
          showHandle: false,
          onSave: onSave,
          onToggleCompleted: onToggleCompleted,
          onRemove: onRemove,
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _TaskDetailContent(
          task: task,
          isActiveDay: isActiveDay,
          showHandle: true,
          onSave: onSave,
          onToggleCompleted: onToggleCompleted,
          onRemove: onRemove,
        ),
      ),
    ),
  );
}

class _TaskDetailContent extends StatefulWidget {
  const _TaskDetailContent({
    required this.task,
    required this.isActiveDay,
    required this.showHandle,
    required this.onSave,
    this.onToggleCompleted,
    this.onRemove,
  });

  final TaskItem task;
  final bool isActiveDay;
  final bool showHandle;
  final Future<void> Function(String title, String description) onSave;
  final VoidCallback? onToggleCompleted;
  final Future<void> Function()? onRemove;

  @override
  State<_TaskDetailContent> createState() => _TaskDetailContentState();
}

class _TaskDetailContentState extends State<_TaskDetailContent> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late bool _completed;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task.title);
    _descriptionController = TextEditingController(
      text: widget.task.description,
    );
    _completed = widget.task.completed;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      await widget.onSave(title, _descriptionController.text);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _remove() async {
    final onRemove = widget.onRemove;
    if (onRemove == null || _saving) return;

    setState(() => _saving = true);
    try {
      await onRemove();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final canSave = _titleController.text.trim().isNotEmpty && !_saving;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, widget.showHandle ? 12 : 22, 22, 20),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isActiveDay
                        ? colors.accentSoft
                        : colors.warningSoft,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                    border: Border.all(
                      color: widget.isActiveDay
                          ? colors.accent.withValues(alpha: 0.25)
                          : colors.warning.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        widget.isActiveDay
                            ? Icons.wb_sunny_outlined
                            : Icons.history_rounded,
                        size: 13,
                        color: widget.isActiveDay
                            ? colors.accent
                            : colors.warning,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.task.date,
                        style: QuireTypography.mono(
                          color: widget.isActiveDay
                              ? colors.accent
                              : colors.warning,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.isActiveDay && widget.onToggleCompleted != null)
                  ActionChip(
                    avatar: Icon(
                      _completed
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: _completed ? colors.accent : colors.textMuted,
                    ),
                    label: Text(_completed ? 'Done' : 'Active'),
                    backgroundColor: colors.surface,
                    side: BorderSide(color: colors.border),
                    shape: const StadiumBorder(),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: _completed ? colors.accent : colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    onPressed: () {
                      setState(() => _completed = !_completed);
                      widget.onToggleCompleted?.call();
                    },
                  ),
                const Spacer(),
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
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              style: textTheme.titleMedium?.copyWith(
                fontSize: 17,
                color: colors.textPrimary,
              ),
              decoration: InputDecoration(
                labelText: 'Task',
                labelStyle: textTheme.labelMedium,
                hintText: 'Task title',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 7,
              keyboardType: TextInputType.multiline,
              style: textTheme.bodyLarge?.copyWith(
                fontSize: 14,
                color: colors.textPrimary,
              ),
              decoration: InputDecoration(
                labelText: 'Description',
                alignLabelWithHint: true,
                labelStyle: textTheme.labelMedium,
                hintText: 'Add plain-text notes, context, or next steps…',
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (widget.isActiveDay && widget.onRemove != null)
                  TextButton.icon(
                    onPressed: _saving ? null : _remove,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: colors.danger,
                    ),
                    label: Text(
                      'Remove',
                      style: textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        color: colors.danger,
                      ),
                    ),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canSave ? _save : null,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
