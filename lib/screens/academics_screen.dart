import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../models/pdf_book.dart';
import '../models/resource_link.dart';
import '../models/subject_item.dart';
import '../providers/academics_provider.dart';
import '../providers/sync_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/linkified_text.dart';
import '../widgets/pdf_book_card.dart';
import '../widgets/quick_read_prompt.dart';
import '../widgets/resource_link_dialog.dart';
import '../widgets/subject_form_dialog.dart';
import 'pdf_viewer_screen.dart';

/// Academics Study Hub: Subject CRUD + Archive + Safe Trash, Syllabus/Resource
/// links, local PDF library with auto-bookmarking viewer, and `+ Read` tasks.
class AcademicsScreen extends StatefulWidget {
  const AcademicsScreen({super.key});

  @override
  State<AcademicsScreen> createState() => _AcademicsScreenState();
}

class _AcademicsScreenState extends State<AcademicsScreen> {
  bool _importingPdf = false;

  Future<void> _addSubject(AcademicsProvider provider) async {
    final result = await showSubjectFormDialog(context);
    if (result == null) return;
    await provider.createSubject(
      name: result.name,
      code: result.code,
      description: result.description,
    );
  }

  Future<void> _editSubject(
    AcademicsProvider provider,
    SubjectItem subject,
  ) async {
    final result = await showSubjectFormDialog(context, existing: subject);
    if (result == null) return;
    await provider.updateSubject(
      subject,
      name: result.name,
      code: result.code,
      description: result.description,
    );
  }

  Future<void> _confirmSafeDeleteSubject(
    AcademicsProvider provider,
    SubjectItem subject,
  ) async {
    final colors = QuireColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Move subject to Trash?'),
        content: Text(
          '“${subject.name}” will be removed from Academics and marked as trashed. '
          'Its local folder stays intact, and when Google Drive sync is enabled its '
          'remote folder is moved to Google Drive Trash (never permanently deleted).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.trashSubject(subject.id);
      if (!mounted) return;
      await context.read<SyncProvider>().trashRemoteSubject(subject.id);
      if (!mounted) return;
      _showToast('Moved “${subject.name}” to Trash');
    }
  }

  Future<void> _addLink(AcademicsProvider provider, SubjectItem subject) async {
    final result = await showResourceLinkDialog(context);
    if (result == null) return;
    await provider.addLink(subject.id, title: result.title, url: result.url);
  }

  Future<void> _editLink(
    AcademicsProvider provider,
    SubjectItem subject,
    ResourceLink link,
  ) async {
    final result = await showResourceLinkDialog(context, existing: link);
    if (result == null) return;
    await provider.updateLink(
      subject.id,
      link,
      title: result.title,
      url: result.url,
    );
  }

  Future<void> _pickAndImportPdf(
    AcademicsProvider provider,
    SubjectItem subject,
  ) async {
    if (_importingPdf) return;
    setState(() => _importingPdf = true);
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const <String>['pdf'],
      );
      if (picked == null) return;

      PdfBook? book;
      final sourcePath = picked.path;
      if (sourcePath != null && sourcePath.isNotEmpty) {
        int totalPages = 0;
        try {
          final doc = await PdfDocument.openFile(sourcePath);
          totalPages = doc.pages.length;
          await doc.dispose();
        } on Object {
          totalPages = 0;
        }
        book = await provider.addPdfFromFile(
          subjectId: subject.id,
          sourcePath: sourcePath,
          originalName: picked.name,
          initialTotalPages: totalPages,
        );
      } else {
        final bytes = await picked.readAsBytes();
        book = await provider.addPdfFromBytes(
          subjectId: subject.id,
          bytes: bytes,
          originalName: picked.name,
        );
      }

      if (mounted && book != null) {
        _showToast('Added “${book.title}”');
      }
    } on Object catch (error) {
      if (mounted) {
        _showToast('Could not import PDF: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _importingPdf = false);
      }
    }
  }

  Future<void> _openPdfViewer(
    AcademicsProvider provider,
    PdfBook book,
  ) async {
    final file = await provider.resolvePdfFile(book);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => PdfViewerScreen(
          book: book,
          filePath: file.path,
          onProgressChanged: (lastPage, totalPages) =>
              provider.updateReadingProgress(
                subjectId: book.subjectId,
                bookId: book.id,
                lastPageRead: lastPage,
                totalPages: totalPages,
              ),
        ),
      ),
    );
  }

  Future<void> _handleQuickRead(PdfBook book) async {
    final taskTitle = await showQuickReadPrompt(context, book: book);
    if (taskTitle == null || !mounted) return;

    await context.read<TodayTasksProvider>().addTask(taskTitle);
    if (!mounted) return;
    _showToast('Added reading task to Today');
  }

  Future<void> _renameBook(
    AcademicsProvider provider,
    SubjectItem subject,
    PdfBook book,
  ) async {
    final controller = TextEditingController(text: book.title);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename PDF'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
          decoration: const InputDecoration(hintText: 'Book title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return;
    await provider.renamePdfBook(subject.id, book.id, result);
  }

  Future<void> _confirmRemoveBook(
    AcademicsProvider provider,
    SubjectItem subject,
    PdfBook book,
  ) async {
    final colors = QuireColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove PDF?'),
        content: Text(
          'Remove “${book.title}” and its local copy from ${subject.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.removePdfBook(subject.id, book);
    }
  }

  void _showToast(String message) {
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
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return Consumer<AcademicsProvider>(
      builder: (context, provider, _) {
        final selected = provider.selectedSubject;
        if (provider.isLoading && provider.allVisibleSubjects.isEmpty) {
          return Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.accent,
              ),
            ),
          );
        }

        if (isDesktop) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(32, 34, 32, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, provider),
                const SizedBox(height: 18),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 260,
                        child: _buildSubjectList(
                          context,
                          provider,
                          bottomPadding: 12,
                        ),
                      ),
                      const SizedBox(width: 22),
                      Expanded(
                        child: selected == null
                            ? _buildEmptyDetailPrompt(context, provider)
                            : _buildSubjectDetail(
                                context,
                                provider,
                                selected,
                                showBack: false,
                                bottomPadding: 28,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Mobile: list view or focused subject detail view.
        if (provider.mobileDetailOpen && selected != null) {
          return _buildSubjectDetail(
            context,
            provider,
            selected,
            showBack: true,
            bottomPadding: 112,
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, provider),
              const SizedBox(height: 16),
              Expanded(
                child: _buildSubjectList(
                  context,
                  provider,
                  bottomPadding: 112,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, AcademicsProvider provider) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final archivedCount = provider.archivedSubjects.length;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 12,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('Academics', style: textTheme.headlineLarge),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                'study hub',
                style: QuireTypography.editorial(
                  color: colors.textMuted,
                  fontSize: 22,
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _ArchiveFilterToggle(
              showArchived: provider.showArchived,
              archivedCount: archivedCount,
              onChanged: provider.setShowArchived,
            ),
            FilledButton.icon(
              onPressed: () => _addSubject(provider),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Subject'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSubjectList(
    BuildContext context,
    AcademicsProvider provider, {
    required double bottomPadding,
  }) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final subjects = provider.displayedSubjects;

    if (subjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(QuireRadius.card),
          border: Border.all(color: colors.subtleDivider),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              provider.showArchived
                  ? Icons.inventory_2_outlined
                  : Icons.menu_book_outlined,
              size: 28,
              color: colors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              provider.showArchived
                  ? 'No archived subjects'
                  : 'No subjects yet',
              style: QuireTypography.editorial(
                color: colors.textPrimary,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              provider.showArchived
                  ? 'Archived subjects stay safely tucked away here.'
                  : 'Add a course to organize PDFs and syllabus links.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      );
    }

    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return ListView.separated(
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: subjects.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final subject = subjects[index];
        final isSelected = subject.id == provider.selectedSubjectId;

        return Material(
          color: isDesktop && isSelected ? colors.accentSoft : colors.surface,
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          child: InkWell(
            onTap: () => provider.selectSubject(subject.id, openDetail: true),
            borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(
                  color: isDesktop && isSelected
                      ? colors.accent.withValues(alpha: 0.35)
                      : colors.border,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                subject.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (subject.code.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Text(
                                subject.code,
                                style: QuireTypography.mono(
                                  color: colors.textMuted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${subject.books.length} PDF${subject.books.length == 1 ? '' : 's'} · '
                          '${subject.links.length} link${subject.links.length == 1 ? '' : 's'}',
                          style: QuireTypography.mono(
                            color: colors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Subject options',
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: colors.textMuted,
                    ),
                    color: colors.elevated,
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          _editSubject(provider, subject);
                        case 'archive':
                          provider.toggleArchiveSubject(subject.id);
                        case 'delete':
                          _confirmSafeDeleteSubject(provider, subject);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(
                        value: 'archive',
                        child: Text(
                          subject.archived ? 'Unarchive' : 'Archive',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Move to Trash',
                          style: TextStyle(color: colors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyDetailPrompt(
    BuildContext context,
    AcademicsProvider provider,
  ) {
    final colors = QuireColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.subtleDivider),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              provider.showArchived
                  ? 'Select an archived subject'
                  : 'Select or add a subject',
              style: QuireTypography.editorial(
                color: colors.textPrimary,
                fontSize: 28,
              ),
            ),
            if (!provider.showArchived) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _addSubject(provider),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New subject'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectDetail(
    BuildContext context,
    AcademicsProvider provider,
    SubjectItem subject, {
    required bool showBack,
    required double bottomPadding,
  }) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        showBack ? 20 : 0,
        showBack ? 10 : 0,
        showBack ? 20 : 0,
        bottomPadding,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(QuireRadius.card),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (showBack) ...[
                    IconButton(
                      tooltip: 'Back to subjects',
                      visualDensity: VisualDensity.compact,
                      onPressed: provider.closeMobileDetail,
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          subject.name,
                          style: textTheme.headlineMedium?.copyWith(
                            fontSize: 22,
                          ),
                        ),
                        if (subject.code.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.elevated,
                              borderRadius: BorderRadius.circular(
                                QuireRadius.pill,
                              ),
                              border: Border.all(color: colors.border),
                            ),
                            child: Text(
                              subject.code,
                              style: QuireTypography.mono(
                                color: colors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        if (subject.archived)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.warningSoft,
                              borderRadius: BorderRadius.circular(
                                QuireRadius.pill,
                              ),
                            ),
                            child: Text(
                              'Archived',
                              style: textTheme.labelMedium?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.warning,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (subject.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  subject.description,
                  style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _editSubject(provider, subject),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => provider.toggleArchiveSubject(subject.id),
                    icon: Icon(
                      subject.archived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                      size: 15,
                    ),
                    label: Text(subject.archived ? 'Unarchive' : 'Archive'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _confirmSafeDeleteSubject(provider, subject),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 15,
                      color: colors.danger,
                    ),
                    label: Text(
                      'Delete',
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (provider.errorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            decoration: BoxDecoration(
              color: colors.dangerSoft,
              borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
              border: Border.all(color: colors.danger.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: colors.danger,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    provider.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  onPressed: provider.clearError,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        // Textbooks & PDFs
        Row(
          children: [
            Expanded(
              child: Text('Textbooks & PDFs', style: textTheme.titleMedium),
            ),
            FilledButton.icon(
              onPressed: _importingPdf
                  ? null
                  : () => _pickAndImportPdf(provider, subject),
              icon: _importingPdf
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_outlined, size: 17),
              label: const Text('Add PDF'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (subject.books.isEmpty)
          _EmptySectionCard(
            icon: Icons.picture_as_pdf_outlined,
            message:
                'No PDFs added yet. Pick a textbook or lecture deck to track reading progress.',
          )
        else
          for (var i = 0; i < subject.books.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            PdfBookCard(
              book: subject.books[i],
              onResume: () => _openPdfViewer(provider, subject.books[i]),
              onQuickRead: () => _handleQuickRead(subject.books[i]),
              onRename: () => _renameBook(provider, subject, subject.books[i]),
              onRemove: () =>
                  _confirmRemoveBook(provider, subject, subject.books[i]),
            ),
          ],
        const SizedBox(height: 26),
        // Syllabus & Resource Links (Compulsory section inside every subject)
        Row(
          children: [
            Expanded(
              child: Text(
                'Syllabus & Resource Links',
                style: textTheme.titleMedium,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _addLink(provider, subject),
              icon: Icon(Icons.add_link_rounded, size: 17, color: colors.accent),
              label: Text(
                'Add Link',
                style: TextStyle(color: colors.accent),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 13),
                backgroundColor: colors.accentSoft,
                side: BorderSide(color: colors.accent.withValues(alpha: 0.25)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (subject.links.isEmpty)
          const _EmptySectionCard(
            icon: Icons.link_rounded,
            message:
                'Add YouTube playlists, course portals, or reference sites for quick access.',
          )
        else
          for (var i = 0; i < subject.links.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _ResourceLinkCard(
              link: subject.links[i],
              onOpen: () => launchExternalUrl(context, subject.links[i].url),
              onEdit: () => _editLink(provider, subject, subject.links[i]),
              onDelete: () =>
                  provider.deleteLink(subject.id, subject.links[i].id),
            ),
          ],
      ],
    );
  }
}

class _ArchiveFilterToggle extends StatelessWidget {
  const _ArchiveFilterToggle({
    required this.showArchived,
    required this.archivedCount,
    required this.onChanged,
  });

  final bool showArchived;
  final int archivedCount;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SegmentPill(
            label: 'Active',
            selected: !showArchived,
            onTap: () => onChanged(false),
          ),
          _SegmentPill(
            label: archivedCount > 0 ? 'Archived ($archivedCount)' : 'Archived',
            selected: showArchived,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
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
      color: selected ? colors.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? colors.accent : colors.textMuted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        border: Border.all(color: colors.subtleDivider),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: colors.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceLinkCard extends StatelessWidget {
  const _ResourceLinkCard({
    required this.link,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final ResourceLink link;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.elevated,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      link.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: colors.accent.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Link options',
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: colors.textMuted,
                ),
                color: colors.elevated,
                onSelected: (value) {
                  if (value == 'edit') {
                    onEdit();
                  } else if (value == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete',
                      style: TextStyle(color: colors.danger),
                    ),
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
