import 'package:material_ui/material_ui.dart';

import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// UI-only Sync Now control for Phase 1 (Google Drive sync arrives in Phase 4).
class SyncStatusButton extends StatelessWidget {
  const SyncStatusButton.sidebar({super.key}) : _compact = false;

  const SyncStatusButton.compact({super.key}) : _compact = true;

  final bool _compact;

  void _showPlaceholderMessage(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Local-only mode — Google Drive sync will connect in Phase 4.',
        ),
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    if (_compact) {
      return IconButton(
        tooltip: 'Sync Now (Phase 4)',
        onPressed: () => _showPlaceholderMessage(context),
        icon: Icon(Icons.sync_rounded, size: 20, color: colors.textMuted),
        style: IconButton.styleFrom(
          minimumSize: const Size(40, 40),
          shape: const CircleBorder(),
        ),
      );
    }

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: () => _showPlaceholderMessage(context),
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Icon(Icons.sync_rounded, size: 17, color: colors.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Sync Now',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 12.5,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      'local only',
                      style: QuireTypography.mono(
                        color: colors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
