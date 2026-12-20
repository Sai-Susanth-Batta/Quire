import 'package:flutter/foundation.dart';

/// Category of a global search result.
enum SearchResultKind {
  page,
  task,
  academics,
}

/// Unified entry returned by [GlobalSearchService].
@immutable
class SearchResult {
  const SearchResult({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    this.dateKey,
    this.subjectId,
    this.badge,
    this.completed = false,
    this.isDeadline = false,
  });

  final SearchResultKind kind;
  final String id;
  final String title;
  final String subtitle;

  /// Populated for task hits so tapping navigates straight to that date.
  final String? dateKey;

  /// Populated for Academics hits (subjects, PDFs, resource links) so tapping
  /// jumps straight to that subject.
  final String? subjectId;

  /// Optional monospace/short pill label (e.g. `PDF`, `Link`, `Subject`).
  final String? badge;

  final bool completed;
  final bool isDeadline;
}
