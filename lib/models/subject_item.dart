import 'package:flutter/foundation.dart';

import 'pdf_book.dart';
import 'resource_link.dart';

/// Academic subject persisted in `meta/subjects.json`.
///
/// Safe delete sets [trashed] = `true` and records [deletedAt] so Phase 4 can
/// map deletions cleanly to Google Drive Trash without permanent data loss.
@immutable
class SubjectItem {
  const SubjectItem({
    required this.id,
    required this.name,
    this.code = '',
    this.description = '',
    this.archived = false,
    this.trashed = false,
    this.deletedAt,
    this.books = const <PdfBook>[],
    this.links = const <ResourceLink>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String code;
  final String description;
  final bool archived;
  final bool trashed;
  final DateTime? deletedAt;
  final List<PdfBook> books;
  final List<ResourceLink> links;
  final DateTime createdAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  SubjectItem copyWith({
    String? id,
    String? name,
    String? code,
    String? description,
    bool? archived,
    bool? trashed,
    Object? deletedAt = _sentinel,
    List<PdfBook>? books,
    List<ResourceLink>? links,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SubjectItem(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      description: description ?? this.description,
      archived: archived ?? this.archived,
      trashed: trashed ?? this.trashed,
      deletedAt: identical(deletedAt, _sentinel)
          ? this.deletedAt
          : deletedAt as DateTime?,
      books: books ?? this.books,
      links: links ?? this.links,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'code': code,
      'description': description,
      'archived': archived,
      'trashed': trashed,
      if (deletedAt != null) 'deletedAt': deletedAt!.toUtc().toIso8601String(),
      'books': books.map((book) => book.toJson()).toList(),
      'links': links.map((link) => link.toJson()).toList(),
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory SubjectItem.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final createdAt = _parseDate(json['createdAt']) ?? fallbackNow;
    final updatedAt = _parseDate(json['updatedAt']) ?? createdAt;

    final rawBooks = json['books'];
    final books = rawBooks is List<dynamic>
        ? rawBooks
              .whereType<Map<String, dynamic>>()
              .map(PdfBook.fromJson)
              .where((book) => book.id.isNotEmpty)
              .toList()
        : const <PdfBook>[];

    final rawLinks = json['links'];
    final links = rawLinks is List<dynamic>
        ? rawLinks
              .whereType<Map<String, dynamic>>()
              .map(ResourceLink.fromJson)
              .where((link) => link.id.isNotEmpty)
              .toList()
        : const <ResourceLink>[];

    return SubjectItem(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Untitled Subject',
      code: (json['code'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      archived: (json['archived'] as bool?) ?? false,
      trashed: (json['trashed'] as bool?) ?? false,
      deletedAt: _parseDate(json['deletedAt'])?.toUtc(),
      books: books,
      links: links,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
    );
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SubjectItem &&
        other.id == id &&
        other.name == name &&
        other.code == code &&
        other.description == description &&
        other.archived == archived &&
        other.trashed == trashed &&
        other.deletedAt == deletedAt &&
        listEquals(other.books, books) &&
        listEquals(other.links, links) &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    code,
    description,
    archived,
    trashed,
    deletedAt,
    Object.hashAll(books),
    Object.hashAll(links),
    createdAt,
    updatedAt,
  );
}

const Object _sentinel = Object();
