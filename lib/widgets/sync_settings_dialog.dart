import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/sync_state.dart';
import '../providers/notification_provider.dart';
import '../providers/sync_provider.dart';
import '../services/oauth_config.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Opens the Sync & Notifications settings dialog (desktop) or bottom sheet
/// (mobile) with Google Drive OAuth, manual Sync Now, setup hints, and
/// morning check-in reminder controls.
Future<void> showSyncSettingsDialog(BuildContext context) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => const Dialog(
        insetPadding: EdgeInsets.all(24),
        child: _SyncSettingsContent(showHandle: false),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const SafeArea(
      top: false,
      child: _SyncSettingsContent(showHandle: true),
    ),
  );
}

class _SyncSettingsContent extends StatelessWidget {
  const _SyncSettingsContent({required this.showHandle});

  static final DateFormat _tsFormat = DateFormat('yyyy-MM-dd HH:mm');

  final bool showHandle;

  Future<void> _pickMorningTime(
    BuildContext context,
    NotificationProvider notifications,
  ) async {
    final parts = notifications.morningReminderTime.split(':');
    final h = parts.length == 2 ? (int.tryParse(parts[0]) ?? 9) : 9;
    final m = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59)),
    );
    if (picked == null) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    await notifications.setMorningReminderTime('$hh:$mm');
  }

  String _statusLabel(SyncStatus status) {
    return switch (status) {
      SyncStatus.signedOut => 'Signed out',
      SyncStatus.idle => 'Ready to sync',
      SyncStatus.syncing => 'Syncing…',
      SyncStatus.synced => 'Synced',
      SyncStatus.error => 'Sync error',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final sync = context.watch<SyncProvider>();
    final notifications = context.watch<NotificationProvider>();

    final statusColor = switch (sync.status) {
      SyncStatus.synced => colors.accent,
      SyncStatus.syncing => colors.accent,
      SyncStatus.error => colors.danger,
      SyncStatus.idle || SyncStatus.signedOut => colors.textMuted,
    };
    final lastSyncedLabel = sync.lastSyncedAt != null
        ? _tsFormat.format(sync.lastSyncedAt!.toLocal())
        : 'Never synced';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, showHandle ? 12 : 22, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Icon(Icons.cloud_outlined, size: 20, color: colors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sync & Reminders', style: textTheme.titleMedium),
                      Text(
                        'google drive backup & local alerts',
                        style: QuireTypography.editorial(
                          color: colors.textMuted,
                          fontSize: 15.5,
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
                    size: 19,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Google Drive Sync Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Google Drive',
                        style: textTheme.titleSmall?.copyWith(fontSize: 14),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(QuireRadius.pill),
                        ),
                        child: Text(
                          _statusLabel(sync.status),
                          style: textTheme.labelMedium?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (sync.accountEmail != null) ...[
                    Text(
                      sync.accountEmail!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    'Last sync: $lastSyncedLabel'
                    '${sync.lastSummary != null ? ' · ${sync.lastSummary}' : ''}',
                    style: QuireTypography.mono(
                      color: colors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Scope: drive.file only · Folder: Quire/',
                    style: QuireTypography.mono(
                      color: colors.textMuted.withValues(alpha: 0.8),
                      fontSize: 10.5,
                    ),
                  ),
                  if (sync.errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        sync.errorMessage!,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.danger,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (sync.isSignedIn) ...[
                        FilledButton.icon(
                          onPressed: sync.isSyncing
                              ? null
                              : () => sync.syncNow(),
                          icon: sync.isSyncing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 17),
                          label: Text(sync.isSyncing ? 'Syncing…' : 'Sync Now'),
                        ),
                        OutlinedButton(
                          onPressed: sync.isSyncing
                              ? null
                              : () => sync.signOut(),
                          child: const Text('Sign out'),
                        ),
                      ] else
                        FilledButton.icon(
                          onPressed: sync.isSyncing
                              ? null
                              : () => sync.signIn(),
                          icon: const Icon(Icons.login_rounded, size: 17),
                          label: const Text('Sign in with Google'),
                        ),
                    ],
                  ),
                  if (!sync.isSignedIn && sync.needsDesktopConfig) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: colors.elevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        OAuthConfig.setupHint,
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 11,
                          height: 1.4,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Local Notifications Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notifications',
                    style: textTheme.titleSmall?.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Morning check-in',
                              style: textTheme.bodyLarge?.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              'Only alerts if unfinished tasks remain from earlier days.',
                              style: textTheme.labelMedium?.copyWith(
                                fontSize: 11.5,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: notifications.morningReminderEnabled,
                        activeThumbColor: colors.accent,
                        onChanged: notifications.setMorningReminderEnabled,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ActionChip(
                        avatar: Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: colors.accent,
                        ),
                        label: Text(notifications.morningReminderTime),
                        backgroundColor: colors.elevated,
                        side: BorderSide(color: colors.border),
                        shape: const StadiumBorder(),
                        labelStyle: QuireTypography.mono(
                          color: colors.accent,
                          fontSize: 11.5,
                        ),
                        onPressed: notifications.morningReminderEnabled
                            ? () => _pickMorningTime(context, notifications)
                            : null,
                      ),
                      if (!kIsWeb && Platform.isAndroid)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final granted = await notifications
                                .requestPermission();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  granted
                                      ? 'Notifications enabled.'
                                      : 'Notification permission denied.',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.notifications_outlined,
                            size: 15,
                          ),
                          label: const Text('Allow alerts'),
                        ),
                    ],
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
