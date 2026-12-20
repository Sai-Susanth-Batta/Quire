import 'package:material_ui/material_ui.dart';

import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Opens the Phase 1 Search placeholder as a floating dialog (desktop)
/// or rounded bottom sheet (mobile).
Future<void> showSearchPlaceholderDialog(BuildContext context) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => const Dialog(
        insetPadding: EdgeInsets.all(24),
        child: _SearchPlaceholderContent(showHandle: false),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const SafeArea(
      top: false,
      child: _SearchPlaceholderContent(showHandle: true),
    ),
  );
}

class _SearchPlaceholderContent extends StatelessWidget {
  const _SearchPlaceholderContent({required this.showHandle});

  final bool showHandle;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, showHandle ? 12 : 24, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showHandle) ...[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(QuireRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Search', style: textTheme.titleMedium),
                      Text(
                        'find across your workspace',
                        style: QuireTypography.editorial(
                          color: colors.textMuted,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 17,
                    color: colors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Global search across Pages, PDFs, and resource links arrives in Phase 2.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
