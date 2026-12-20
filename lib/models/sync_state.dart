import 'package:flutter/foundation.dart';

/// Current synchronization state displayed by the Sync status button and modal.
enum SyncStatus {
  signedOut,
  idle,
  syncing,
  synced,
  error,
}

/// Summary returned by a single two-way Google Drive sync pass.
@immutable
class SyncResult {
  const SyncResult({
    this.uploaded = 0,
    this.downloaded = 0,
    this.trashedFolders = 0,
    required this.completedAt,
  });

  final int uploaded;
  final int downloaded;
  final int trashedFolders;
  final DateTime completedAt;

  String get summaryLabel {
    final parts = <String>[];
    if (uploaded > 0) parts.add('$uploaded up');
    if (downloaded > 0) parts.add('$downloaded down');
    if (trashedFolders > 0) parts.add('$trashedFolders trashed');
    return parts.isEmpty ? 'Up to date' : parts.join(' · ');
  }
}
