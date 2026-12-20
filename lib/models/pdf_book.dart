import 'package:flutter/foundation.dart';

/// Textbook or lecture PDF linked under `academics/<subject-id>/<fileName>`.
@immutable
class PdfBook {
  const PdfBook({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.fileName,
    this.lastPageRead = 1,
    this.totalPages = 0,
    required this.addedAt,
    required this.updatedAt,
  });

  final String id;
  final String subjectId;
  final String title;
  final String fileName;

  /// 1-indexed latest page viewed by the user.
  final int lastPageRead;

  /// Total page count reported by the PDF viewer (`0` before first open).
  final int totalPages;
  final DateTime addedAt;

  /// UTC timestamp prepared for Phase 4 Last-Saved-Wins Drive sync.
  final DateTime updatedAt;

  /// Normalized reading progress between `0.0` and `1.0`.
  double get progress {
    if (totalPages <= 0) return 0.0;
    return (lastPageRead / totalPages).clamp(0.0, 1.0);
  }

  /// Monospace page indicator, e.g. `p. 164 / 620`.
  String get pageIndicator {
    if (totalPages > 0) {
      final safePage = lastPageRead.clamp(1, totalPages);
      return 'p. $safePage / $totalPages';
    }
    if (lastPageRead > 1) {
      return 'p. $lastPageRead';
    }
    return 'p. 1 / —';
  }

  /// Pre-filled task text for the `+ Read` quick reading task prompt.
  String get suggestedReadTask {
    final page = lastPageRead > 0 ? lastPageRead : 1;
    return 'Read $title — pp. $page–';
  }

  PdfBook copyWith({
    String? id,
    String? subjectId,
    String? title,
    String? fileName,
    int? lastPageRead,
    int? totalPages,
    DateTime? addedAt,
    DateTime? updatedAt,
  }) {
    return PdfBook(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      lastPageRead: lastPageRead ?? this.lastPageRead,
      totalPages: totalPages ?? this.totalPages,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'subjectId': subjectId,
      'title': title,
      'fileName': fileName,
      'lastPageRead': lastPageRead,
      'totalPages': totalPages,
      'addedAt': addedAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory PdfBook.fromJson(Map<String, dynamic> json) {
    final fallbackNow = DateTime.now().toUtc();
    final addedAt = _parseDate(json['addedAt']) ?? fallbackNow;
    final updatedAt = _parseDate(json['updatedAt']) ?? addedAt;
    final rawLastPage = (json['lastPageRead'] as num?)?.toInt() ?? 1;
    final rawTotal = (json['totalPages'] as num?)?.toInt() ?? 0;

    return PdfBook(
      id: (json['id'] as String?) ?? '',
      subjectId: (json['subjectId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled PDF',
      fileName: (json['fileName'] as String?) ?? '',
      lastPageRead: rawLastPage < 1 ? 1 : rawLastPage,
      totalPages: rawTotal < 0 ? 0 : rawTotal,
      addedAt: addedAt.toUtc(),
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
    return other is PdfBook &&
        other.id == id &&
        other.subjectId == subjectId &&
        other.title == title &&
        other.fileName == fileName &&
        other.lastPageRead == lastPageRead &&
        other.totalPages == totalPages &&
        other.addedAt == addedAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    subjectId,
    title,
    fileName,
    lastPageRead,
    totalPages,
    addedAt,
    updatedAt,
  );
}
