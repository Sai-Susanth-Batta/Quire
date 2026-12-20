import 'package:flutter/foundation.dart';

/// External syllabus or course resource link attached to a subject.
@immutable
class ResourceLink {
  const ResourceLink({
    required this.id,
    required this.title,
    required this.url,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String url;
  final DateTime createdAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  ResourceLink copyWith({
    String? id,
    String? title,
    String? url,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ResourceLink(
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'url': url,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ResourceLink.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final createdAt = _parseDate(json['createdAt']) ?? fallbackNow;
    final updatedAt = _parseDate(json['updatedAt']) ?? createdAt;
    return ResourceLink(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      url: (json['url'] as String?) ?? '',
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
    return other is ResourceLink &&
        other.id == id &&
        other.title == title &&
        other.url == url &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, title, url, createdAt, updatedAt);
}
