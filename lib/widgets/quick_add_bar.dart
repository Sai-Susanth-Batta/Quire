import 'package:material_ui/material_ui.dart';

import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Tactile quick-add input card for creating tasks on the active logical date.
class QuickAddBar extends StatefulWidget {
  const QuickAddBar({super.key, required this.onAddTask});

  final Future<void> Function(String title) onAddTask;

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _hasText = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final next = _controller.text.trim().isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  Future<void> _submit() async {
    final title = _controller.text.trim();
    if (title.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      await widget.onAddTask(title);
      if (!mounted) return;
      _controller.clear();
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

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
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
                hintText: 'Add a task for today…',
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
    );
  }
}
