import 'package:material_ui/material_ui.dart';

import '../models/pdf_book.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Squircle card representing a textbook or lecture PDF with a progress bar,
/// monospace page indicator, **Resume** button, and **`+ Read`** quick task button.
class PdfBookCard extends StatelessWidget {
  const PdfBookCard({
    super.key,
    required this.book,
    required this.onResume,
    required this.onQuickRead,
    required this.onRename,
    required this.onRemove,
  });

  final PdfBook book;
  final VoidCallback onResume;
  final VoidCallback onQuickRead;
  final VoidCallback onRename;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final progress = book.progress;
    final percentLabel = book.totalPages > 0
        ? '${(progress * 100).round()}%'
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(QuireRadius.card),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 19,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          book.pageIndicator,
                          style: QuireTypography.mono(
                            color: colors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        if (percentLabel != null)
                          Text(
                            percentLabel,
                            style: QuireTypography.mono(
                              color: colors.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Book options',
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: colors.textMuted,
                ),
                color: colors.elevated,
                onSelected: (value) {
                  if (value == 'rename') {
                    onRename();
                  } else if (value == 'remove') {
                    onRemove();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text(
                      'Remove PDF',
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: colors.elevated,
              valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onResume,
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text('Resume'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onQuickRead,
                  icon: Icon(
                    Icons.add_task_rounded,
                    size: 15.5,
                    color: colors.accent,
                  ),
                  label: Text(
                    '+ Read',
                    style: textTheme.labelLarge?.copyWith(
                      fontSize: 12.5,
                      color: colors.accent,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    backgroundColor: colors.accentSoft,
                    side: BorderSide(
                      color: colors.accent.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
