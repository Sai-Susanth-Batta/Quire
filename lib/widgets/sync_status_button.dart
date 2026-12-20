import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/sync_state.dart';
import '../providers/sync_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import 'sync_settings_dialog.dart';

/// Live Google Drive Sync button reflecting Signed Out, Idle, Syncing, Synced,
/// or Error states. Tapping opens the Sync & Reminders modal; when signed in on
/// desktop, a quick inline icon button also triggers an immediate sync.
class SyncStatusButton extends StatelessWidget {
  const SyncStatusButton.sidebar({super.key}) : _compact = false;

  const SyncStatusButton.compact({super.key}) : _compact = true;

  static final DateFormat _shortTimeFormat = DateFormat('HH:mm');

  final bool _compact;

  Color _dotColor(BuildContext context, SyncStatus status) {
    final colors = QuireColors.of(context);
    return switch (status) {
      SyncStatus.synced => colors.accent,
      SyncStatus.syncing => colors.accent,
      SyncStatus.error => colors.danger,
      SyncStatus.idle => colors.warning,
      SyncStatus.signedOut => colors.textMuted.withValues(alpha: 0.45),
    };
  }

  String _subtitle(SyncProvider sync) {
    return switch (sync.status) {
      SyncStatus.signedOut => 'signed out',
      SyncStatus.idle => 'ready',
      SyncStatus.syncing => 'syncing…',
      SyncStatus.synced =>
        sync.lastSyncedAt != null
            ? 'synced ${_shortTimeFormat.format(sync.lastSyncedAt!.toLocal())}'
            : 'synced',
      SyncStatus.error => 'sync error',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final sync = context.watch<SyncProvider>();
    final dotColor = _dotColor(context, sync.status);

    if (_compact) {
      return Stack(
        alignment: Alignment.center,
        children: [
          IconButton(
            tooltip: 'Sync & Reminders',
            onPressed: () {
              if (sync.isSignedIn && !sync.isSyncing) {
                sync.syncNow();
              } else {
                showSyncSettingsDialog(context);
              }
            },
            onLongPress: () => showSyncSettingsDialog(context),
            icon: sync.isSyncing
                ? SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accent,
                    ),
                  )
                : Icon(
                    Icons.sync_rounded,
                    size: 20,
                    color: sync.status == SyncStatus.error
                        ? colors.danger
                        : colors.textMuted,
                  ),
            style: IconButton.styleFrom(
              minimumSize: const Size(40, 40),
              shape: const CircleBorder(),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                width: 6.5,
                height: 6.5,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: () => showSyncSettingsDialog(context),
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              if (sync.isSyncing)
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                )
              else
                Icon(
                  Icons.sync_rounded,
                  size: 17,
                  color: sync.status == SyncStatus.error
                      ? colors.danger
                      : colors.textMuted,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Sync & Alerts',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 12.5,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      _subtitle(sync),
                      style: QuireTypography.mono(
                        color: sync.status == SyncStatus.error
                            ? colors.danger
                            : colors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (sync.isSignedIn && !sync.isSyncing)
                IconButton(
                  tooltip: 'Sync Now',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  onPressed: () => sync.syncNow(),
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: colors.accent,
                  ),
                )
              else
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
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
