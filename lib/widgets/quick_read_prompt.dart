import 'package:material_ui/material_ui.dart';

import '../models/pdf_book.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Tiny inline prompt pre-filled with `"Read <Book Title> — pp. <page>–"`
/// so users can add a reading goal straight onto Today.
Future<String?> showQuickReadPrompt(
  BuildContext context, {
  required PdfBook book,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _QuickReadDialog(book: book),
  );
}

class _QuickReadDialog extends StatefulWidget {
  const _QuickReadDialog({required this.book});

  final PdfBook book;

  @override
  State<_QuickReadDialog> createState() => _QuickReadDialogState();
}

class _QuickReadDialogState extends State<_QuickReadDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final initial = widget.book.suggestedReadTask;
    _controller = TextEditingController(text: initial);
    _controller.selection = TextSelection.collapsed(offset: initial.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final canAdd = _controller.text.trim().isNotEmpty;

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.add_task_rounded,
                    size: 19,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Add reading task to Today',
                      style: textTheme.titleMedium?.copyWith(fontSize: 15.5),
                    ),
                  ),
                  Text(
                    widget.book.pageIndicator,
                    style: QuireTypography.mono(
                      color: colors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  hintText: 'Read chapter or page range…',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: canAdd ? _submit : null,
                    child: const Text('Add to Today'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
