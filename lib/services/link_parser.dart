import 'package:flutter/foundation.dart';

/// Parsed segment from plain text containing `[label](url)` or bare URLs.
@immutable
class LinkTextSpanData {
  const LinkTextSpanData.text(this.text) : url = null;

  const LinkTextSpanData.link({required this.text, required this.url});

  final String text;
  final String? url;

  bool get isLink => url != null;
}

/// Lightweight extracted link summary for quick-open chips.
@immutable
class ParsedLink {
  const ParsedLink({required this.label, required this.url});

  final String label;
  final String url;
}

/// Parses Markdown inline links `[label](url)` and auto-detected bare URLs
/// (`https://...`, `http://...`, `www....`) with safe trailing punctuation trim.
abstract final class LinkParser {
  static final RegExp _tokenPattern = RegExp(
    r'\[([^\[\]]+)\]\((https?://[^\s)]+|www\.[^\s)]+)\)|(https?://[^\s<>()\[\]]+|www\.[^\s<>()\[\]]+)',
    caseSensitive: false,
  );

  static List<LinkTextSpanData> tokenize(String input) {
    if (input.isEmpty) return const <LinkTextSpanData>[];

    final spans = <LinkTextSpanData>[];
    var cursor = 0;

    for (final match in _tokenPattern.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(LinkTextSpanData.text(input.substring(cursor, match.start)));
      }

      final markdownLabel = match.group(1);
      final markdownUrl = match.group(2);
      final bareUrl = match.group(3);

      if (markdownLabel != null && markdownUrl != null) {
        spans.add(
          LinkTextSpanData.link(
            text: markdownLabel,
            url: normalizeUrl(markdownUrl),
          ),
        );
        cursor = match.end;
      } else if (bareUrl != null) {
        final trimmed = _trimTrailingPunctuation(bareUrl);
        final trailing = bareUrl.substring(trimmed.length);
        spans.add(
          LinkTextSpanData.link(
            text: trimmed,
            url: normalizeUrl(trimmed),
          ),
        );
        if (trailing.isNotEmpty) {
          spans.add(LinkTextSpanData.text(trailing));
        }
        cursor = match.end;
      }
    }

    if (cursor < input.length) {
      spans.add(LinkTextSpanData.text(input.substring(cursor)));
    }
    return spans;
  }

  /// Extracts unique clickable links from [input] preserving first-seen order.
  static List<ParsedLink> extractLinks(String input) {
    final seen = <String>{};
    final links = <ParsedLink>[];
    for (final span in tokenize(input)) {
      final url = span.url;
      if (url == null || !seen.add(url)) continue;
      links.add(ParsedLink(label: span.text, url: url));
    }
    return links;
  }

  /// Ensures `www.` URLs gain an `https://` scheme before launching.
  static String normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('http://') ||
        trimmed.toLowerCase().startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  static String _trimTrailingPunctuation(String raw) {
    var end = raw.length;
    while (end > 0) {
      final ch = raw[end - 1];
      if (ch == '.' || ch == ',' || ch == ';' || ch == ':' || ch == '!' || ch == '?') {
        end--;
      } else {
        break;
      }
    }
    return raw.substring(0, end);
  }
}
