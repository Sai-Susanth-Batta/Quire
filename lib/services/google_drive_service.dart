import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as auth_io;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/sync_state.dart';
import 'oauth_config.dart';

/// User-facing exception thrown when OAuth is unconfigured or sign-in fails.
class DriveAuthException implements Exception {
  const DriveAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Manages Google OAuth 2.0 (`drive.file` scope only) and two-way sync between
/// Quire's local app documents directory and the `Quire/` folder in Drive.
class GoogleDriveService {
  GoogleDriveService({Directory? baseDirectory})
    : _baseDirectoryOverride = baseDirectory;

  static const String rootFolderName = 'Quire';
  static const String _folderMime = 'application/vnd.google-apps.folder';
  static const List<String> _scopes = <String>[drive.DriveApi.driveFileScope];
  static const Duration _skewTolerance = Duration(seconds: 2);

  final Directory? _baseDirectoryOverride;

  bool _androidInitDone = false;
  GoogleSignInAccount? _androidAccount;
  auth_io.AutoRefreshingAuthClient? _desktopClient;
  String? _accountEmail;

  bool get isSupportedPlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  bool get isDesktopPlatform =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  bool get isSignedIn => _androidAccount != null || _desktopClient != null;

  String? get accountEmail => _accountEmail;

  bool get needsDesktopConfig =>
      isDesktopPlatform && !OAuthConfig.hasDesktopCredentials;

  Future<Directory> _baseDir() async {
    return _baseDirectoryOverride ?? await getApplicationDocumentsDirectory();
  }

  Future<void> _ensureAndroidInitialized() async {
    if (_androidInitDone) return;
    final serverId = OAuthConfig.androidServerClientId.trim();
    await GoogleSignIn.instance.initialize(
      serverClientId: serverId.isEmpty ? null : serverId,
    );
    _androidInitDone = true;
  }

  /// Attempts silent session restore on Android; returns the signed-in email
  /// if available, otherwise `null` without prompting the user.
  Future<String?> restoreSession() async {
    if (kIsWeb || !Platform.isAndroid) {
      return _accountEmail;
    }

    try {
      await _ensureAndroidInitialized();
      final account = await GoogleSignIn.instance
          .attemptLightweightAuthentication();
      if (account == null) return null;
      _androidAccount = account;
      _accountEmail = account.email;
      return _accountEmail;
    } on Object {
      return null;
    }
  }

  /// Signs in interactively via Google Credential Manager (Android) or local
  /// loopback HTTP OAuth consent flow (Windows/desktop).
  Future<String> signIn() async {
    if (!isSupportedPlatform) {
      throw const DriveAuthException(
        'Google Drive sync is supported on Android and Windows desktop.',
      );
    }

    if (Platform.isAndroid) {
      await _ensureAndroidInitialized();
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: _scopes,
      );
      final authz =
          await account.authorizationClient.authorizationForScopes(_scopes) ??
          await account.authorizationClient.authorizeScopes(_scopes);
      if (authz.accessToken.isEmpty) {
        throw const DriveAuthException(
          'Google Drive permission was not granted.',
        );
      }
      _androidAccount = account;
      _accountEmail = account.email;
      return account.email;
    }

    // Desktop loopback OAuth flow.
    if (!OAuthConfig.hasDesktopCredentials) {
      throw const DriveAuthException(
        'Missing desktop OAuth Client ID. Pass '
        '--dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_ID=… '
        'and --dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET=… when building.',
      );
    }

    final clientId = auth_io.ClientId(
      OAuthConfig.desktopClientId.trim(),
      OAuthConfig.desktopClientSecret.trim().isEmpty
          ? null
          : OAuthConfig.desktopClientSecret.trim(),
    );

    final client = await auth_io.clientViaUserConsent(
      clientId,
      _scopes,
      (String consentUrl) async {
        final uri = Uri.parse(consentUrl);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
    );

    _desktopClient?.close();
    _desktopClient = client;

    // Fetch display email via Drive about endpoint (works with drive.file).
    try {
      final api = drive.DriveApi(client);
      final about = await api.about.get($fields: 'user(emailAddress)');
      _accountEmail = about.user?.emailAddress ?? 'Google Account';
    } on Object {
      _accountEmail = 'Google Account';
    }
    return _accountEmail!;
  }

  Future<void> signOut() async {
    if (!kIsWeb && Platform.isAndroid && _androidInitDone) {
      try {
        await GoogleSignIn.instance.signOut();
      } on Object {
        // Clear local session regardless.
      }
    }
    _androidAccount = null;
    _desktopClient?.close();
    _desktopClient = null;
    _accountEmail = null;
  }

  Future<({drive.DriveApi api, http.Client? ephemeralClient})>
  _authenticatedApi() async {
    if (!kIsWeb && Platform.isAndroid) {
      final account = _androidAccount;
      if (account == null) {
        throw const DriveAuthException('Not signed in to Google Drive.');
      }
      final authz =
          await account.authorizationClient.authorizationForScopes(_scopes) ??
          await account.authorizationClient.authorizeScopes(_scopes);
      if (authz.accessToken.isEmpty) {
        throw const DriveAuthException(
          'Google Drive access token expired. Please sign in again.',
        );
      }
      final bearerClient = _BearerAuthClient(authz.accessToken);
      return (api: drive.DriveApi(bearerClient), ephemeralClient: bearerClient);
    }

    final desktop = _desktopClient;
    if (desktop == null) {
      throw const DriveAuthException('Not signed in to Google Drive.');
    }
    return (api: drive.DriveApi(desktop), ephemeralClient: null);
  }

  /// Performs a full two-way sync of `meta/`, `tasks/`, `pages/`, and
  /// `academics/<subject-id>/` using `modifiedTime` conflict resolution.
  Future<SyncResult> syncAll() async {
    final session = await _authenticatedApi();
    final api = session.api;

    var uploaded = 0;
    var downloaded = 0;
    var trashedFolders = 0;

    try {
      final base = await _baseDir();
      final rootId = await _ensureFolder(api, rootFolderName, parentId: null);
      final metaId = await _ensureFolder(api, 'meta', parentId: rootId);
      final tasksId = await _ensureFolder(api, 'tasks', parentId: rootId);
      final pagesId = await _ensureFolder(api, 'pages', parentId: rootId);
      final academicsId = await _ensureFolder(
        api,
        'academics',
        parentId: rootId,
      );

      // 1. Sync meta/subjects.json and meta/recurring.json (never preferences.json).
      final metaCounts = await _syncDirectory(
        api,
        localDir: Directory(_join(<String>[base.path, 'meta'])),
        remoteFolderId: metaId,
        allowedNames: const <String>{'subjects.json', 'recurring.json'},
        mimeType: 'application/json',
      );
      uploaded += metaCounts.uploaded;
      downloaded += metaCounts.downloaded;

      // 2. Determine trashed subjects so we move their remote folders to Trash
      //    and skip uploading files from them.
      final trashedSubjectIds = await _readTrashedSubjectIds(base);
      if (trashedSubjectIds.isNotEmpty) {
        final remoteSubjectFolders = await _listChildren(
          api,
          academicsId,
          foldersOnly: true,
        );
        for (final folder in remoteSubjectFolders) {
          final name = folder.name;
          final id = folder.id;
          if (name == null || id == null) continue;
          if (trashedSubjectIds.contains(name)) {
            await api.files.update(drive.File()..trashed = true, id);
            trashedFolders++;
          }
        }
      }

      // 3. Sync tasks/*.json.
      final taskCounts = await _syncDirectory(
        api,
        localDir: Directory(_join(<String>[base.path, 'tasks'])),
        remoteFolderId: tasksId,
        extensionFilter: '.json',
        mimeType: 'application/json',
      );
      uploaded += taskCounts.uploaded;
      downloaded += taskCounts.downloaded;

      // 4. Sync pages/*.md.
      final pageCounts = await _syncDirectory(
        api,
        localDir: Directory(_join(<String>[base.path, 'pages'])),
        remoteFolderId: pagesId,
        extensionFilter: '.md',
        mimeType: 'text/markdown',
      );
      uploaded += pageCounts.uploaded;
      downloaded += pageCounts.downloaded;

      // 5. Sync academics/<subject-id>/*.pdf (skipping trashed subjects).
      final localAcademicsDir = Directory(_join(<String>[base.path, 'academics']));
      if (!await localAcademicsDir.exists()) {
        await localAcademicsDir.create(recursive: true);
      }

      final subjectIds = <String>{};
      await for (final entity in localAcademicsDir.list(followLinks: false)) {
        if (entity is Directory) {
          final name = _basename(entity.path);
          if (!trashedSubjectIds.contains(name)) {
            subjectIds.add(name);
          }
        }
      }

      final remoteFolders = await _listChildren(
        api,
        academicsId,
        foldersOnly: true,
      );
      final remoteFolderMap = <String, String>{};
      for (final folder in remoteFolders) {
        final name = folder.name;
        final id = folder.id;
        if (name == null || id == null || trashedSubjectIds.contains(name)) {
          continue;
        }
        remoteFolderMap[name] = id;
        subjectIds.add(name);
      }

      for (final subjectId in subjectIds) {
        final remoteSubId =
            remoteFolderMap[subjectId] ??
            await _ensureFolder(api, subjectId, parentId: academicsId);
        final localSubDir = Directory(
          _join(<String>[localAcademicsDir.path, subjectId]),
        );
        final pdfCounts = await _syncDirectory(
          api,
          localDir: localSubDir,
          remoteFolderId: remoteSubId,
          extensionFilter: '.pdf',
          mimeType: 'application/pdf',
        );
        uploaded += pdfCounts.uploaded;
        downloaded += pdfCounts.downloaded;
      }

      return SyncResult(
        uploaded: uploaded,
        downloaded: downloaded,
        trashedFolders: trashedFolders,
        completedAt: DateTime.now().toUtc(),
      );
    } finally {
      session.ephemeralClient?.close();
    }
  }

  /// Safely moves `Quire/academics/<subjectId>/` to **Google Drive Trash**
  /// (`trashed: true`) instead of permanently deleting it.
  Future<bool> trashSubjectFolder(String subjectId) async {
    if (!isSignedIn) return false;
    final session = await _authenticatedApi();
    final api = session.api;

    try {
      final rootId = await _findFolder(api, rootFolderName, parentId: null);
      if (rootId == null) return false;
      final academicsId = await _findFolder(api, 'academics', parentId: rootId);
      if (academicsId == null) return false;
      final subjectFolderId = await _findFolder(
        api,
        subjectId,
        parentId: academicsId,
      );
      if (subjectFolderId == null) return false;

      await api.files.update(drive.File()..trashed = true, subjectFolderId);
      return true;
    } finally {
      session.ephemeralClient?.close();
    }
  }

  Future<({int uploaded, int downloaded})> _syncDirectory(
    drive.DriveApi api, {
    required Directory localDir,
    required String remoteFolderId,
    Set<String>? allowedNames,
    String? extensionFilter,
    required String mimeType,
  }) async {
    if (!await localDir.exists()) {
      await localDir.create(recursive: true);
    }

    var uploaded = 0;
    var downloaded = 0;

    final localFiles = <String, File>{};
    await for (final entity in localDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = _basename(entity.path);
      if (name.endsWith('.tmp')) continue;
      if (allowedNames != null && !allowedNames.contains(name)) continue;
      if (extensionFilter != null && !name.endsWith(extensionFilter)) continue;
      localFiles[name] = entity;
    }

    final remoteFilesList = await _listChildren(
      api,
      remoteFolderId,
      foldersOnly: false,
    );
    final remoteFiles = <String, drive.File>{};
    for (final file in remoteFilesList) {
      final name = file.name;
      if (name == null || file.id == null) continue;
      if (allowedNames != null && !allowedNames.contains(name)) continue;
      if (extensionFilter != null && !name.endsWith(extensionFilter)) continue;
      remoteFiles[name] = file;
    }

    final allNames = <String>{...localFiles.keys, ...remoteFiles.keys};
    for (final name in allNames) {
      final local = localFiles[name];
      final remote = remoteFiles[name];

      if (local != null && remote == null) {
        final created = await _uploadFile(
          api,
          local: local,
          name: name,
          parentId: remoteFolderId,
          mimeType: mimeType,
        );
        await _alignLocalTimestamp(local, created.modifiedTime);
        uploaded++;
      } else if (local == null && remote != null) {
        final target = File(_join(<String>[localDir.path, name]));
        await _downloadFile(api, remoteId: remote.id!, target: target);
        await _alignLocalTimestamp(target, remote.modifiedTime);
        downloaded++;
      } else if (local != null && remote != null) {
        final localMod = (await local.lastModified()).toUtc();
        final remoteMod = remote.modifiedTime?.toUtc();
        if (remoteMod == null) continue;

        final diff = remoteMod.difference(localMod);
        if (diff > _skewTolerance) {
          await _downloadFile(api, remoteId: remote.id!, target: local);
          await _alignLocalTimestamp(local, remoteMod);
          downloaded++;
        } else if (diff < -_skewTolerance) {
          final updated = await _uploadFile(
            api,
            local: local,
            name: name,
            parentId: remoteFolderId,
            existingFileId: remote.id,
            mimeType: mimeType,
          );
          await _alignLocalTimestamp(local, updated.modifiedTime);
          uploaded++;
        }
      }
    }

    return (uploaded: uploaded, downloaded: downloaded);
  }

  Future<drive.File> _uploadFile(
    drive.DriveApi api, {
    required File local,
    required String name,
    required String parentId,
    String? existingFileId,
    required String mimeType,
  }) async {
    final length = await local.length();
    final media = drive.Media(local.openRead(), length, contentType: mimeType);

    if (existingFileId != null) {
      final meta = drive.File()
        ..name = name
        ..modifiedTime = (await local.lastModified()).toUtc();
      return api.files.update(
        meta,
        existingFileId,
        uploadMedia: media,
        $fields: 'id,name,modifiedTime',
      );
    }

    final meta = drive.File()
      ..name = name
      ..parents = <String>[parentId]
      ..modifiedTime = (await local.lastModified()).toUtc();
    return api.files.create(
      meta,
      uploadMedia: media,
      $fields: 'id,name,modifiedTime',
    );
  }

  Future<void> _downloadFile(
    drive.DriveApi api, {
    required String remoteId,
    required File target,
  }) async {
    final response = await api.files.get(
      remoteId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (response is! drive.Media) return;

    final temp = File('${target.path}.tmp');
    final sink = temp.openWrite();
    try {
      await response.stream.pipe(sink);
    } finally {
      await sink.close();
    }

    try {
      await temp.rename(target.path);
    } on FileSystemException {
      await target.writeAsBytes(await temp.readAsBytes(), flush: true);
      if (await temp.exists()) {
        await temp.delete();
      }
    }
  }

  Future<void> _alignLocalTimestamp(File file, DateTime? remoteTime) async {
    if (remoteTime == null) return;
    try {
      await file.setLastModified(remoteTime.toUtc());
    } on Object {
      // Ignore if filesystem rejects timestamp adjustment.
    }
  }

  Future<Set<String>> _readTrashedSubjectIds(Directory base) async {
    try {
      final file = File(_join(<String>[base.path, 'meta', 'subjects.json']));
      if (!await file.exists()) return const <String>{};
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const <String>{};
      final decoded = jsonDecode(raw);
      final list = decoded is Map<String, dynamic> ? decoded['subjects'] : null;
      if (list is! List<dynamic>) return const <String>{};

      final trashed = <String>{};
      for (final entry in list) {
        if (entry is Map<String, dynamic> && entry['trashed'] == true) {
          final id = entry['id'];
          if (id is String && id.isNotEmpty) trashed.add(id);
        }
      }
      return trashed;
    } on Object {
      return const <String>{};
    }
  }

  Future<String?> _findFolder(
    drive.DriveApi api,
    String name, {
    required String? parentId,
  }) async {
    final escaped = _escapeQuery(name);
    final parentClause = parentId == null
        ? "'root' in parents"
        : "'$parentId' in parents";
    final result = await api.files.list(
      q: "name = '$escaped' and mimeType = '$_folderMime' and $parentClause and trashed = false",
      spaces: 'drive',
      pageSize: 10,
      $fields: 'files(id,name)',
    );
    final files = result.files;
    if (files == null || files.isEmpty) return null;
    return files.first.id;
  }

  Future<String> _ensureFolder(
    drive.DriveApi api,
    String name, {
    required String? parentId,
  }) async {
    final existing = await _findFolder(api, name, parentId: parentId);
    if (existing != null) return existing;

    final folder = drive.File()
      ..name = name
      ..mimeType = _folderMime
      ..parents = parentId == null ? null : <String>[parentId];
    final created = await api.files.create(folder, $fields: 'id,name');
    return created.id!;
  }

  Future<List<drive.File>> _listChildren(
    drive.DriveApi api,
    String folderId, {
    required bool foldersOnly,
  }) async {
    final mimeClause = foldersOnly
        ? "mimeType = '$_folderMime'"
        : "mimeType != '$_folderMime'";
    final files = <drive.File>[];
    String? pageToken;

    do {
      final result = await api.files.list(
        q: "'$folderId' in parents and $mimeClause and trashed = false",
        spaces: 'drive',
        pageSize: 100,
        pageToken: pageToken,
        $fields: 'nextPageToken,files(id,name,modifiedTime,mimeType)',
      );
      if (result.files != null) {
        files.addAll(result.files!);
      }
      pageToken = result.nextPageToken;
    } while (pageToken != null && pageToken.isNotEmpty);

    return files;
  }

  static String _escapeQuery(String value) => value.replaceAll("'", "\\'");

  static String _basename(String filePath) {
    final segments = filePath.split(RegExp(r'[\\/]'));
    return segments.isEmpty ? filePath : segments.last;
  }

  static String _join(List<String> parts) => parts.join(Platform.pathSeparator);
}

class _BearerAuthClient extends http.BaseClient {
  _BearerAuthClient(this._accessToken);

  final String _accessToken;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}
