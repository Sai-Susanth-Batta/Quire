import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/search_result.dart';
import '../models/task_item.dart';
import '../providers/academics_provider.dart';
import '../providers/calendar_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/pages_provider.dart';
import '../providers/today_tasks_provider.dart';
import '../services/global_search_service.dart';
import '../services/local_task_storage.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Opens the live Global Search modal (desktop dialog or mobile bottom sheet)
/// searching across Pages, Tasks (all dates), and Academics (Subjects, PDFs,
/// and Syllabus/Resource links).
Future<void> showGlobalSearchDialog(
  BuildContext context, {
  required LocalTaskStorage taskStorage,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: _GlobalSearchContent(
          taskStorage: taskStorage,
          showHandle: false,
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
        child: _GlobalSearchContent(
          taskStorage: taskStorage,
          showHandle: true,
        ),
      ),
    ),
  );
}

enum _SearchFilter { all, pages, tasks, academics }

class _GlobalSearchContent extends StatefulWidget {
  const _GlobalSearchContent({
    required this.taskStorage,
    required this.showHandle,
  });

  final LocalTaskStorage taskStorage;
  final bool showHandle;

  @override
  State<_GlobalSearchContent> createState() => _GlobalSearchContentState();
}

class _GlobalSearchContentState extends State<_GlobalSearchContent> {
  static const GlobalSearchService _searchService = GlobalSearchService();
  final TextEditingController _queryController = TextEditingController();
  _SearchFilter _filter = _SearchFilter.all;
  List<TaskItem> _allTasks = const <TaskItem>[];
  bool _loadingTasks = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await widget.taskStorage.loadAllTasks();
      if (!mounted) return;
      setState(() {
        _allTasks = tasks;
        _loadingTasks = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _loadingTasks = false);
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _openResult(SearchResult result) {
    final nav = context.read<NavigationProvider>();
    final pages = context.read<PagesProvider>();
    final calendar = context.read<CalendarProvider>();
    final today = context.read<TodayTasksProvider>();
    final academics = context.read<AcademicsProvider>();

    Navigator.of(context).pop();

    switch (result.kind) {
      case SearchResultKind.page:
        nav.selectTab(QuireTab.pages);
        pages.selectPage(result.id, openEditor: true);
      case SearchResultKind.task:
        final dateKey = result.dateKey;
        if (dateKey == null || dateKey == today.activeDateKey) {
          nav.selectTab(QuireTab.today);
        } else {
          nav.selectTab(QuireTab.calendar);
          calendar.selectDate(dateKey);
        }
      case SearchResultKind.academics:
        nav.selectTab(QuireTab.academics);
        final subjectId = result.subjectId;
        if (subjectId != null && subjectId.isNotEmpty) {
          academics.selectSubject(subjectId, openDetail: true);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final pages = context.watch<PagesProvider>().pages;
    final subjects = context.watch<AcademicsProvider>().allVisibleSubjects;

    final allResults = _searchService.search(
      rawQuery: _queryController.text,
      pages: pages,
      tasks: _allTasks,
      subjects: subjects,
    );
    final filtered = allResults.where((r) {
      return switch (_filter) {
        _SearchFilter.all => true,
        _SearchFilter.pages => r.kind == SearchResultKind.page,
        _SearchFilter.tasks => r.kind == SearchResultKind.task,
        _SearchFilter.academics => r.kind == SearchResultKind.academics,
      };
    }).toList();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 580),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, widget.showHandle ? 12 : 20, 20, 18),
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
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryController,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search pages, tasks, PDFs, or links…',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: colors.accent,
                      ),
                      suffixIcon: _queryController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear',
                              onPressed: () {
                                _queryController.clear();
                                setState(() {});
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: colors.textMuted,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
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
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: 'All',
                    selected: _filter == _SearchFilter.all,
                    onTap: () => setState(() => _filter = _SearchFilter.all),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'Pages',
                    selected: _filter == _SearchFilter.pages,
                    onTap: () => setState(() => _filter = _SearchFilter.pages),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'Tasks',
                    selected: _filter == _SearchFilter.tasks,
                    onTap: () => setState(() => _filter = _SearchFilter.tasks),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'Academics',
                    selected: _filter == _SearchFilter.academics,
                    onTap: () =>
                        setState(() => _filter = _SearchFilter.academics),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_loadingTasks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: colors.accent,
                  backgroundColor: colors.surface,
                ),
              ),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        _queryController.text.trim().isEmpty
                            ? 'No pages, subjects, or tasks yet.'
                            : 'No matches for “${_queryController.text.trim()}”.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) => _ResultRow(
                        result: filtered[index],
                        onTap: () => _openResult(filtered[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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
      color: selected ? colors.accentSoft : colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(
              color: selected
                  ? colors.accent.withValues(alpha: 0.3)
                  : colors.border,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? colors.accent : colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.result, required this.onTap});

  final SearchResult result;
  final VoidCallback onTap;

  IconData _iconFor(SearchResult result) {
    if (result.kind == SearchResultKind.page) return Icons.article_outlined;
    if (result.kind == SearchResultKind.academics) {
      return switch (result.badge) {
        'PDF' => Icons.picture_as_pdf_outlined,
        'Link' => Icons.link_rounded,
        _ => Icons.menu_book_outlined,
      };
    }
    return result.isDeadline
        ? Icons.flag_outlined
        : Icons.check_circle_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isPage = result.kind == SearchResultKind.page;
    final isAcademics = result.kind == SearchResultKind.academics;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: result.isDeadline
                      ? colors.warningSoft
                      : (isPage || isAcademics
                            ? colors.accentSoft
                            : colors.elevated),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _iconFor(result),
                  size: 16.5,
                  color: result.isDeadline
                      ? colors.warning
                      : (isPage || isAcademics
                            ? colors.accent
                            : colors.textMuted),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isPage
                          ? QuireTypography.editorial(
                              color: colors.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            )
                          : textTheme.bodyLarge?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: result.completed
                                  ? colors.textMuted
                                  : colors.textPrimary,
                            ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      result.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (result.badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.elevated,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    result.badge!,
                    style: QuireTypography.mono(
                      color: colors.textMuted,
                      fontSize: 10,
                    ),
                  ),
                ),
              ] else if (result.dateKey != null) ...[
                const SizedBox(width: 8),
                Text(
                  result.dateKey!,
                  style: QuireTypography.mono(
                    color: result.isDeadline
                        ? colors.warning
                        : colors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
