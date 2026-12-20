import 'package:material_ui/material_ui.dart';

import '../models/subject_item.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Result emitted from [showSubjectFormDialog].
@immutable
class SubjectFormResult {
  const SubjectFormResult({
    required this.name,
    required this.code,
    required this.description,
  });

  final String name;
  final String code;
  final String description;
}

/// Opens a compact dialog (desktop) or bottom sheet (mobile) to create or edit
/// an academic subject.
Future<SubjectFormResult?> showSubjectFormDialog(
  BuildContext context, {
  SubjectItem? existing,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<SubjectFormResult>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _SubjectFormContent(existing: existing, showHandle: false),
      ),
    );
  }
  return showModalBottomSheet<SubjectFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: _SubjectFormContent(existing: existing, showHandle: true),
      ),
    ),
  );
}

class _SubjectFormContent extends StatefulWidget {
  const _SubjectFormContent({this.existing, required this.showHandle});

  final SubjectItem? existing;
  final bool showHandle;

  @override
  State<_SubjectFormContent> createState() => _SubjectFormContentState();
}

class _SubjectFormContentState extends State<_SubjectFormContent> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _descController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _codeController = TextEditingController(text: widget.existing?.code ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(
      SubjectFormResult(
        name: name,
        code: _codeController.text.trim(),
        description: _descController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;
    final canSave = _nameController.text.trim().isNotEmpty;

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
              isEdit ? 'Edit subject' : 'New subject',
              style: textTheme.titleMedium?.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Subject name',
                hintText: 'e.g., Operating Systems',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Course code (optional)',
                hintText: 'e.g., CS-301',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Short note (optional)',
                alignLabelWithHint: true,
                hintText: 'Professor, semester, or syllabus overview…',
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
                  child: Text(isEdit ? 'Save' : 'Add subject'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
