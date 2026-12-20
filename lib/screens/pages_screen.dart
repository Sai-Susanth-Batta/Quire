import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/note_page.dart';
import '../providers/pages_provider.dart';
import '../services/link_parser.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/linkified_text.dart';

/// Notion-style lightweight Markdown pages screen stored as `pages/<uuid>.md`.
class PagesScreen extends StatefulWidget {
  const PagesScreen({super.key});

  @override
  State<PagesScreen> createState() => _PagesScreenState();
}

class _PagesScreenState extends State<PagesScreen> {
  static final DateFormat _updatedFormat = DateFormat('yyyy-MM-dd HH:mm');

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  String? _loadedPageId;
  bool _previewMode = false;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _syncControllers(NotePage? page) {
    final nextId = page?.id;
    if (nextId == _loadedPageId) {
      // Reflect external rename cleanly without clobbering active typing.
      if (page != null && _titleController.text != page.title) {
        final cursor = _titleController.selection;
        _titleController.text = page.title;
        if (cursor.isValid && cursor.end <= page.title.length) {
          _titleController.selection = cursor;
        }
      }
      return;
    }

    _loadedPageId = nextId;
    _titleController.text = page?.title ?? '';
    _contentController.text = page?.content ?? '';
    _previewMode = false;
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    PagesProvider provider,
    NotePage page,
  ) async {
    final controller = TextEditingController(text: page.title);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename page'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
          decoration: const InputDecoration(hintText: 'Page title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return;
    await provider.renamePage(page.id, result);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PagesProvider provider,
    NotePage page,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete page?'),
        content: Text('“${page.title}” will be removed from local storage.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: QuireColors.of(context).danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.deletePage(page.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    return Consumer<PagesProvider>(
      builder: (context, provider, _) {
        final selected = provider.selectedPage;
        _syncControllers(selected);

        if (provider.isLoading && provider.pages.isEmpty) {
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
                _buildHeader(context, provider, showNewButton: true),
                const SizedBox(height: 20),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 252,
                        child: _buildPageList(
                          context,
                          provider,
                          bottomPadding: 12,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: selected == null
                            ? _buildEmptyEditorPrompt(context, provider)
                            : _buildEditorSurface(
                                context,
                                provider,
                                selected,
                                showBack: false,
                                bottomPadding: 20,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Mobile layout: list view or focused editor view.
        if (provider.mobileEditorOpen && selected != null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 98),
            child: _buildEditorSurface(
              context,
              provider,
              selected,
              showBack: true,
              bottomPadding: 18,
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, provider, showNewButton: true),
              const SizedBox(height: 16),
              Expanded(
                child: _buildPageList(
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

  Widget _buildHeader(
    BuildContext context,
    PagesProvider provider, {
    required bool showNewButton,
  }) {
    final colors = QuireColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Pages',
                style: QuireTypography.editorial(
                  color: colors.textPrimary,
                  fontSize: 38,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  'notes & links',
                  style: QuireTypography.editorial(
                    color: colors.textMuted,
                    fontSize: 21,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showNewButton)
          FilledButton.icon(
            onPressed: () => provider.createPage(title: 'Untitled'),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New'),
          ),
      ],
    );
  }

  Widget _buildPageList(
    BuildContext context,
    PagesProvider provider, {
    required double bottomPadding,
  }) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final pages = provider.pages;

    if (pages.isEmpty) {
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
            Icon(Icons.article_outlined, size: 28, color: colors.textMuted),
            const SizedBox(height: 10),
            Text(
              'No pages yet',
              style: QuireTypography.editorial(
                color: colors.textPrimary,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Capture notes, outlines, and clickable reference links.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: pages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final page = pages[index];
        final isSelected = page.id == provider.selectedPageId;
        final isDesktop = MediaQuery.sizeOf(context).width >= 800;

        return Material(
          color: isDesktop && isSelected ? colors.accentSoft : colors.surface,
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          child: InkWell(
            onTap: () => provider.selectPage(page.id, openEditor: true),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          page.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: QuireTypography.editorial(
                            color: colors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          page.snippet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            fontSize: 12.5,
                            color: colors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _updatedFormat.format(page.updatedAt.toLocal()),
                          style: QuireTypography.mono(
                            color: colors.textMuted.withValues(alpha: 0.8),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Page options',
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: colors.textMuted,
                    ),
                    color: colors.elevated,
                    onSelected: (value) {
                      if (value == 'rename') {
                        _showRenameDialog(context, provider, page);
                      } else if (value == 'delete') {
                        _confirmDelete(context, provider, page);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'rename',
                        child: Text('Rename'),
                      ),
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
      },
    );
  }

  Widget _buildEmptyEditorPrompt(
    BuildContext context,
    PagesProvider provider,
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
              'Select or start a page',
              style: QuireTypography.editorial(
                color: colors.textPrimary,
                fontSize: 28,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => provider.createPage(title: 'Untitled'),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New page'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorSurface(
    BuildContext context,
    PagesProvider provider,
    NotePage page, {
    required bool showBack,
    required double bottomPadding,
  }) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final extractedLinks = LinkParser.extractLinks(_contentController.text);
    final statusLabel = provider.isSaving || provider.hasPendingSave
        ? 'saving…'
        : 'saved ${_updatedFormat.format(page.updatedAt.toLocal())}';

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.border),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 16, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (showBack)
                IconButton(
                  tooltip: 'Back to pages',
                  visualDensity: VisualDensity.compact,
                  onPressed: provider.closeMobileEditor,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: colors.textMuted,
                  ),
                ),
              _EditorModeToggle(
                previewMode: _previewMode,
                onChanged: (preview) => setState(() => _previewMode = preview),
              ),
              const Spacer(),
              Text(
                statusLabel,
                style: QuireTypography.mono(
                  color: colors.textMuted,
                  fontSize: 10.5,
                ),
              ),
              IconButton(
                tooltip: 'Rename page',
                visualDensity: VisualDensity.compact,
                onPressed: () => _showRenameDialog(context, provider, page),
                icon: Icon(
                  Icons.drive_file_rename_outline_rounded,
                  size: 18,
                  color: colors.textMuted,
                ),
              ),
              IconButton(
                tooltip: 'Delete page',
                visualDensity: VisualDensity.compact,
                onPressed: () => _confirmDelete(context, provider, page),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: colors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleController,
            onChanged: (value) =>
                provider.updatePageDraft(page.id, title: value),
            style: QuireTypography.editorial(
              color: colors.textPrimary,
              fontSize: 32,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: 'Page title',
              hintStyle: QuireTypography.editorial(
                color: colors.textMuted,
                fontSize: 32,
              ),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          Divider(color: colors.subtleDivider, height: 18),
          Expanded(
            child: _previewMode
                ? SingleChildScrollView(
                    child: _contentController.text.trim().isEmpty
                        ? Text(
                            'Nothing written yet. Switch to Write to begin.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textMuted,
                            ),
                          )
                        : LinkifiedText(
                            text: _contentController.text,
                            style: textTheme.bodyLarge?.copyWith(
                              fontSize: 15,
                              height: 1.65,
                              color: colors.textPrimary,
                            ),
                          ),
                  )
                : TextField(
                    controller: _contentController,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    onChanged: (value) {
                      provider.updatePageDraft(page.id, content: value);
                      setState(() {});
                    },
                    style: textTheme.bodyLarge?.copyWith(
                      fontSize: 14.5,
                      height: 1.65,
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          'Write freely… Paste any URL or [label](https://…) to create a clickable link.',
                      hintStyle: textTheme.bodyMedium?.copyWith(
                        color: colors.textMuted,
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
          ),
          if (extractedLinks.isNotEmpty && !_previewMode) ...[
            Divider(color: colors.subtleDivider, height: 18),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < extractedLinks.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    ActionChip(
                      avatar: Icon(
                        Icons.open_in_new_rounded,
                        size: 13.5,
                        color: colors.accent,
                      ),
                      label: Text(
                        extractedLinks[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      backgroundColor: colors.accentSoft,
                      side: BorderSide(
                        color: colors.accent.withValues(alpha: 0.25),
                      ),
                      shape: const StadiumBorder(),
                      labelStyle: textTheme.labelMedium?.copyWith(
                        color: colors.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      onPressed: () =>
                          launchExternalUrl(context, extractedLinks[i].url),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EditorModeToggle extends StatelessWidget {
  const _EditorModeToggle({
    required this.previewMode,
    required this.onChanged,
  });

  final bool previewMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.elevated,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeChip(
            label: 'Write',
            selected: !previewMode,
            onTap: () => onChanged(false),
          ),
          _ModeChip(
            label: 'Read',
            selected: previewMode,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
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
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? colors.accent : colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
