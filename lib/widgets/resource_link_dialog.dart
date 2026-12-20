import 'package:material_ui/material_ui.dart';

import '../models/resource_link.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Result emitted from [showResourceLinkDialog].
@immutable
class ResourceLinkResult {
  const ResourceLinkResult({required this.title, required this.url});

  final String title;
  final String url;
}

/// Compact dialog (desktop) or bottom sheet (mobile) for adding or editing a
/// syllabus/resource link inside a subject.
Future<ResourceLinkResult?> showResourceLinkDialog(
  BuildContext context, {
  ResourceLink? existing,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<ResourceLinkResult>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _ResourceLinkForm(existing: existing, showHandle: false),
      ),
    );
  }
  return showModalBottomSheet<ResourceLinkResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _ResourceLinkForm(existing: existing, showHandle: true),
      ),
    ),
  );
}

class _ResourceLinkForm extends StatefulWidget {
  const _ResourceLinkForm({this.existing, required this.showHandle});

  final ResourceLink? existing;
  final bool showHandle;

  @override
  State<_ResourceLinkForm> createState() => _ResourceLinkFormState();
}

class _ResourceLinkFormState extends State<_ResourceLinkForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.existing?.title ?? '',
    );
    _urlController = TextEditingController(text: widget.existing?.url ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    if (title.isEmpty || url.isEmpty) return;
    Navigator.of(context).pop(ResourceLinkResult(title: title, url: url));
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;
    final canSave =
        _titleController.text.trim().isNotEmpty &&
        _urlController.text.trim().isNotEmpty;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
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
            Text(
              isEdit ? 'Edit link' : 'Add syllabus or resource link',
              style: textTheme.titleMedium?.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g., MIT 18.06 YouTube Playlist',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'URL',
                hintText: 'https://…',
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: canSave ? _submit : null,
                  child: Text(isEdit ? 'Save' : 'Add link'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
