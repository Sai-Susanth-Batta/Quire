import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/sync_state.dart';
import '../services/google_drive_service.dart';
import '../services/local_preferences_service.dart';

/// State controller for Google Drive OAuth, manual & background sync triggers,
/// debounced local-change sync, and remote Drive Trash on subject deletion.
class SyncProvider extends ChangeNotifier {
  SyncProvider({
    GoogleDriveService? driveService,
    LocalPreferencesService? preferencesService,
    this.onRemoteDataDownloaded,
  }) : _driveService = driveService ?? GoogleDriveService(),
       _prefsService = preferencesService ?? LocalPreferencesService();

  final GoogleDriveService _driveService;
  final LocalPreferencesService _prefsService;

  /// Fired after a sync downloads newer files from Google Drive so providers
  /// reload their fresh local state cleanly.
  Future<void> Function()? onRemoteDataDownloaded;

  Timer? _foregroundTimer;
  Timer? _changeDebounce;
  bool _disposed = false;
  bool _isSyncing = false;

  SyncStatus _status = SyncStatus.signedOut;
  String? _accountEmail;
  DateTime? _lastSyncedAt;
  String? _lastSummary;
  String? _errorMessage;

  SyncStatus get status => _status;
  bool get isSignedIn => _driveService.isSignedIn;
  bool get isSyncing => _isSyncing;
  bool get needsDesktopConfig => _driveService.needsDesktopConfig;
  bool get needsOAuthConfig => _driveService.needsOAuthConfig;
  String? get accountEmail => _accountEmail;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastSummary => _lastSummary;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    final prefs = await _prefsService.loadPreferences();
    _lastSyncedAt = prefs.lastSyncedAt;
    _accountEmail = prefs.driveAccountEmail;

    final restoredEmail = await _driveService.restoreSession(
      fallbackEmail: _accountEmail,
    );
    if (restoredEmail != null) {
      _accountEmail = restoredEmail;
      _status = SyncStatus.idle;
      _startForegroundTimer();
      _notifySafely();
      await syncNow(silentIfSignedOut: true);
    } else {
      _accountEmail = null;
      _status = SyncStatus.signedOut;
      _notifySafely();
    }
  }

  Future<bool> signIn() async {
    _errorMessage = null;
    _notifySafely();

    try {
      final email = await _driveService.signIn();
      _accountEmail = email;
      _status = SyncStatus.idle;
      final prefs = await _prefsService.loadPreferences();
      await _prefsService.savePreferences(
        prefs.copyWith(driveAccountEmail: email),
      );
      _startForegroundTimer();
      _notifySafely();
      await syncNow(silentIfSignedOut: true);
      return true;
    } on Object catch (error) {
      _status = SyncStatus.error;
      _errorMessage = error.toString();
      _notifySafely();
      return false;
    }
  }

  Future<void> signOut() async {
    _foregroundTimer?.cancel();
    _changeDebounce?.cancel();
    await _driveService.signOut();
    _accountEmail = null;
    _status = SyncStatus.signedOut;
    _errorMessage = null;
    _lastSummary = null;
    final prefs = await _prefsService.loadPreferences();
    await _prefsService.savePreferences(
      prefs.copyWith(driveAccountEmail: null),
    );
    _notifySafely();
  }

  /// Schedules a gentle debounced sync after local mutations when signed in.
  void scheduleDebouncedSync() {
    if (!_driveService.isSignedIn || _disposed) return;
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(seconds: 5), () {
      syncNow(silentIfSignedOut: true);
    });
  }

  /// Runs a lightweight sync when the app resumes if the user is signed in.
  void onAppResumed() {
    if (!_driveService.isSignedIn) return;
    syncNow(silentIfSignedOut: true);
  }

  Future<void> syncNow({bool silentIfSignedOut = false}) async {
    if (!_driveService.isSignedIn) {
      if (!silentIfSignedOut) {
        _status = SyncStatus.signedOut;
        _notifySafely();
      }
      return;
    }
    if (_isSyncing) return;

    _changeDebounce?.cancel();
    _isSyncing = true;
    _status = SyncStatus.syncing;
    _errorMessage = null;
    _notifySafely();

    try {
      final result = await _driveService.syncAll();
      _lastSyncedAt = result.completedAt;
      _lastSummary = result.summaryLabel;
      _status = SyncStatus.synced;

      final prefs = await _prefsService.loadPreferences();
      await _prefsService.savePreferences(
        prefs.copyWith(
          lastSyncedAt: result.completedAt,
          driveAccountEmail: _accountEmail,
        ),
      );

      if (result.downloaded > 0) {
        await onRemoteDataDownloaded?.call();
      }
    } on Object catch (error) {
      if (!_driveService.isSignedIn) {
        _foregroundTimer?.cancel();
        _accountEmail = null;
        _status = SyncStatus.signedOut;
      } else {
        _status = SyncStatus.error;
      }
      _errorMessage = error.toString();
    } finally {
      _isSyncing = false;
      _notifySafely();
    }
  }

  /// Moves a deleted subject's folder in Google Drive to Trash (`trashed: true`)
  /// when signed in. Falls back quietly when offline or signed out.
  Future<void> trashRemoteSubject(String subjectId) async {
    if (!_driveService.isSignedIn) return;
    try {
      await _driveService.trashSubjectFolder(subjectId);
    } on Object catch (error) {
      _errorMessage = 'Could not trash folder on Drive yet: $error';
      _notifySafely();
    }
  }

  void _startForegroundTimer() {
    _foregroundTimer?.cancel();
    if (_disposed || !_driveService.isSignedIn) return;
    _foregroundTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => syncNow(silentIfSignedOut: true),
    );
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _foregroundTimer?.cancel();
    _changeDebounce?.cancel();
    unawaited(_driveService.dispose());
    super.dispose();
  }
}
