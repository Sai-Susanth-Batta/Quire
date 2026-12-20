import '../models/note_page.dart';
import '../models/search_result.dart';
import '../models/subject_item.dart';
import '../models/task_item.dart';

/// Stateless global search across Pages, all-date Tasks, and Academics
/// (Subject names, textbook PDF titles, and syllabus/resource links).
class GlobalSearchService {
  const GlobalSearchService();

  List<SearchResult> search({
    required String rawQuery,
    required List<NotePage> pages,
    required List<TaskItem> tasks,
    List<SubjectItem> subjects = const <SubjectItem>[],
  }) {
    final query = rawQuery.trim().toLowerCase();
    final results = <SearchResult>[];
    final visibleSubjects = subjects.where((s) => !s.trashed).toList();

    if (query.isEmpty) {
      for (final page in pages.take(5)) {
        results.add(
          SearchResult(
            kind: SearchResultKind.page,
            id: page.id,
            title: page.title,
            subtitle: page.snippet,
          ),
        );
      }

      for (final subject in visibleSubjects.take(5)) {
        results.add(
          SearchResult(
            kind: SearchResultKind.academics,
            id: subject.id,
            subjectId: subject.id,
            badge: subject.archived ? 'Archived' : 'Subject',
            title: subject.name,
            subtitle: _subjectSubtitle(subject),
          ),
        );
      }

      final recentTasks = tasks.where((t) => !t.dropped).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      for (final task in recentTasks.take(5)) {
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

    for (final subject in visibleSubjects) {
      final nameMatch = subject.name.toLowerCase().contains(query);
      final codeMatch = subject.code.toLowerCase().contains(query);
      final descMatch = subject.description.toLowerCase().contains(query);
      if (nameMatch || codeMatch || descMatch) {
        results.add(
          SearchResult(
            kind: SearchResultKind.academics,
            id: subject.id,
            subjectId: subject.id,
            badge: subject.archived ? 'Archived' : 'Subject',
            title: subject.name,
            subtitle: _subjectSubtitle(subject),
          ),
        );
      }

      for (final book in subject.books) {
        final titleMatch = book.title.toLowerCase().contains(query);
        final fileMatch = book.fileName.toLowerCase().contains(query);
        if (!titleMatch && !fileMatch) continue;
        results.add(
          SearchResult(
            kind: SearchResultKind.academics,
            id: book.id,
            subjectId: subject.id,
            badge: 'PDF',
            title: book.title,
            subtitle: '${subject.name} · ${book.pageIndicator}',
          ),
        );
      }

      for (final link in subject.links) {
        final titleMatch = link.title.toLowerCase().contains(query);
        final urlMatch = link.url.toLowerCase().contains(query);
        if (!titleMatch && !urlMatch) continue;
        results.add(
          SearchResult(
            kind: SearchResultKind.academics,
            id: link.id,
            subjectId: subject.id,
            badge: 'Link',
            title: link.title,
            subtitle: '${subject.name} · ${link.url}',
          ),
        );
      }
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

    return results;
  }

  String _subjectSubtitle(SubjectItem subject) {
    final parts = <String>[];
    if (subject.code.isNotEmpty) parts.add(subject.code);
    parts.add('${subject.books.length} PDF${subject.books.length == 1 ? '' : 's'}');
    parts.add('${subject.links.length} link${subject.links.length == 1 ? '' : 's'}');
    return parts.join(' · ');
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
