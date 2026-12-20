import 'package:flutter/foundation.dart';

/// Lightweight note page stored as `pages/<page-uuid>.md`.
@immutable
class NotePage {
  const NotePage({
    required this.id,
    required this.title,
    this.content = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  NotePage copyWith({
    String? id,
    String? title,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NotePage(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Short plain-text preview snippet for page cards and search results.
  String get snippet {
    final compact = content
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (compact.isEmpty) return 'Empty page';
    if (compact.length <= 120) return compact;
    return '${compact.substring(0, 117)}…';
  }

  /// Serializes this page as Markdown with minimal YAML-style frontmatter.
  String toMarkdownFile() {
    final escapedTitle = title.replaceAll('\n', ' ').trim();
    final safeTitle = escapedTitle.isEmpty ? 'Untitled' : escapedTitle;
    return '---\n'
        'title: $safeTitle\n'
        'createdAt: ${createdAt.toUtc().toIso8601String()}\n'
        'updatedAt: ${updatedAt.toUtc().toIso8601String()}\n'
        '---\n'
        '$content';
  }

  /// Parses a `.md` file with optional frontmatter, gracefully handling raw
  /// Markdown files created outside Quire.
  factory NotePage.fromMarkdownFile({
    required String id,
    required String raw,
    required DateTime fallbackTimestamp,
  }) {
    final normalized = raw.replaceAll('\r\n', '\n');
    final fallbackUtc = fallbackTimestamp.toUtc();

    if (normalized.startsWith('---\n')) {
      final closingIndex = normalized.indexOf('\n---\n', 4);
      final trailingClosing = closingIndex == -1 && normalized.endsWith('\n---')
          ? normalized.length - 4
          : -1;
      final headerEnd = closingIndex != -1 ? closingIndex : trailingClosing;

      if (headerEnd != -1) {
        final header = normalized.substring(4, headerEnd);
        final bodyStart = closingIndex != -1 ? closingIndex + 5 : normalized.length;
        final body = bodyStart <= normalized.length
            ? normalized.substring(bodyStart)
            : '';

        String? parsedTitle;
        DateTime? parsedCreated;
        DateTime? parsedUpdated;

        for (final line in header.split('\n')) {
          final sep = line.indexOf(':');
          if (sep == -1) continue;
          final key = line.substring(0, sep).trim();
          final value = line.substring(sep + 1).trim();
          switch (key) {
            case 'title':
              parsedTitle = value;
            case 'createdAt':
              parsedCreated = DateTime.tryParse(value)?.toUtc();
            case 'updatedAt':
              parsedUpdated = DateTime.tryParse(value)?.toUtc();
          }
        }

        final created = parsedCreated ?? fallbackUtc;
        final updated = parsedUpdated ?? created;
        return NotePage(
          id: id,
          title: (parsedTitle == null || parsedTitle.isEmpty)
              ? 'Untitled'
              : parsedTitle,
          content: body,
          createdAt: created,
          updatedAt: updated,
        );
      }
    }

    // Fallback for plain Markdown files without frontmatter.
    final lines = normalized.split('\n');
    var derivedTitle = 'Untitled';
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      derivedTitle = trimmed.startsWith('#')
          ? trimmed.replaceFirst(RegExp(r'^#+\s*'), '').trim()
          : trimmed;
      if (derivedTitle.isEmpty) derivedTitle = 'Untitled';
      break;
    }

    return NotePage(
      id: id,
      title: derivedTitle,
      content: normalized,
      createdAt: fallbackUtc,
      updatedAt: fallbackUtc,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotePage &&
        other.id == id &&
        other.title == title &&
        other.content == content &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, title, content, createdAt, updatedAt);
}
