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
    this.completed = false,
    this.isDeadline = false,
  });

  final SearchResultKind kind;
  final String id;
  final String title;
  final String subtitle;

  /// Populated for task hits so tapping navigates straight to that date.
  final String? dateKey;
  final bool completed;
  final bool isDeadline;
}
