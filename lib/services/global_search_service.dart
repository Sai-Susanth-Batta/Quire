import '../models/note_page.dart';
import '../models/search_result.dart';
import '../models/task_item.dart';

/// Stateless global search across Pages, all-date Tasks, and future Academics
/// items (Phase 3 placeholder hook).
class GlobalSearchService {
  const GlobalSearchService();

  List<SearchResult> search({
    required String rawQuery,
    required List<NotePage> pages,
    required List<TaskItem> tasks,
    List<SearchResult> academicsItems = const <SearchResult>[],
  }) {
    final query = rawQuery.trim().toLowerCase();
    final results = <SearchResult>[];

    if (query.isEmpty) {
      // Show recent pages and upcoming/active tasks as quick-jump suggestions.
      for (final page in pages.take(6)) {
        results.add(
          SearchResult(
            kind: SearchResultKind.page,
            id: page.id,
            title: page.title,
            subtitle: page.snippet,
          ),
        );
      }

      final recentTasks = tasks.where((t) => !t.dropped).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      for (final task in recentTasks.take(6)) {
        results.add(
          SearchResult(
            kind: SearchResultKind.task,
            id: task.id,
            title: task.title,
            subtitle: _taskSubtitle(task),
            dateKey: task.date,
            completed: task.completed,
            isDeadline: task.isDeadline,
          ),
        );
      }
      return results;
    }

    for (final page in pages) {
      final titleMatch = page.title.toLowerCase().contains(query);
      final contentMatch = page.content.toLowerCase().contains(query);
      if (!titleMatch && !contentMatch) continue;
      results.add(
        SearchResult(
          kind: SearchResultKind.page,
          id: page.id,
          title: page.title,
          subtitle: contentMatch
              ? _matchSnippet(page.content, query)
              : page.snippet,
        ),
      );
    }

    final matchedTasks = <TaskItem>[];
    for (final task in tasks) {
      final titleMatch = task.title.toLowerCase().contains(query);
      final descMatch = task.description.toLowerCase().contains(query);
      final dateMatch = task.date.contains(query);
      if (!titleMatch && !descMatch && !dateMatch) continue;
      matchedTasks.add(task);
    }
    matchedTasks.sort((a, b) => b.date.compareTo(a.date));

    for (final task in matchedTasks) {
      results.add(
        SearchResult(
          kind: SearchResultKind.task,
          id: task.id,
          title: task.title,
          subtitle: task.description.trim().isNotEmpty
              ? _matchSnippet(task.description, query)
              : _taskSubtitle(task),
          dateKey: task.date,
          completed: task.completed,
          isDeadline: task.isDeadline,
        ),
      );
    }

    for (final item in academicsItems) {
      if (item.title.toLowerCase().contains(query) ||
          item.subtitle.toLowerCase().contains(query)) {
        results.add(item);
      }
    }

    return results;
  }

  String _taskSubtitle(TaskItem task) {
    if (task.dropped) return 'Dropped';
    if (task.isDeadline) {
      return task.deadlineTime != null
          ? 'Deadline · ${task.deadlineTime}'
          : 'Deadline';
    }
    return task.completed ? 'Completed' : 'Scheduled task';
  }

  String _matchSnippet(String content, String query) {
    final compact = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    final idx = compact.toLowerCase().indexOf(query);
    if (idx == -1 || compact.length <= 96) {
      return compact.length <= 96 ? compact : '${compact.substring(0, 93)}…';
    }
    final start = (idx - 28).clamp(0, compact.length);
    final end = (idx + query.length + 52).clamp(0, compact.length);
    final prefix = start > 0 ? '…' : '';
    final suffix = end < compact.length ? '…' : '';
    return '$prefix${compact.substring(start, end)}$suffix';
  }
}
