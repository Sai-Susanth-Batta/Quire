import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/link_parser.dart';
import '../theme/quire_colors.dart';

/// Opens an external HTTP/HTTPS link cleanly with calm user feedback on failure.
Future<void> launchExternalUrl(BuildContext context, String rawUrl) async {
  final normalized = LinkParser.normalizeUrl(rawUrl);
  final uri = Uri.tryParse(normalized);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    _showLinkError(context, 'Invalid link: $rawUrl');
    return;
  }

  try {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      _showLinkError(context, 'Could not open $normalized');
    }
  } on Object {
    if (context.mounted) {
      _showLinkError(context, 'Could not open $normalized');
    }
  }
}

void _showLinkError(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 3),
    ),
  );
}

/// Displays text with clickable Markdown `[label](url)` links and auto-detected
/// bare URLs (`https://`, `http://`, `www.`).
class LinkifiedText extends StatefulWidget {
  const LinkifiedText({
    super.key,
    required this.text,
    this.style,
    this.linkStyle,
  });

  final String text;
  final TextStyle? style;
  final TextStyle? linkStyle;

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final colors = QuireColors.of(context);
    final baseStyle = widget.style ?? Theme.of(context).textTheme.bodyLarge;
    final effectiveLinkStyle =
        widget.linkStyle ??
        baseStyle?.copyWith(
          color: colors.accent,
          decoration: TextDecoration.underline,
          decorationColor: colors.accent.withValues(alpha: 0.55),
          fontWeight: FontWeight.w500,
        );

    final segments = LinkParser.tokenize(widget.text);
    final children = <InlineSpan>[];

    for (final segment in segments) {
      if (segment.isLink) {
        final targetUrl = segment.url!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => launchExternalUrl(context, targetUrl);
        _recognizers.add(recognizer);
        children.add(
          TextSpan(
            text: segment.text,
            style: effectiveLinkStyle,
            recognizer: recognizer,
          ),
        );
      } else {
        children.add(TextSpan(text: segment.text, style: baseStyle));
      }
    }

    return SelectableText.rich(
      TextSpan(children: children, style: baseStyle),
    );
  }
}
