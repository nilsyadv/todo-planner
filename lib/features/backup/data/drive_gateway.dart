import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

/// Web OAuth client ID, passed at build time:
/// `flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com`
/// See docs/google-drive-setup.md. A client ID is not a secret.
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

bool _googleReady = false;

/// Google sign-in must be initialized once per app run; the login screen and
/// Drive backup share it.
Future<void> ensureGoogleSignInReady(String serverClientId) async {
  if (_googleReady) return;
  await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
  _googleReady = true;
}

/// Hidden, per-app Drive storage: only this app can see these files, they do
/// not show up in the user's Drive, and the scope is the narrowest one.
const driveAppDataScope = 'https://www.googleapis.com/auth/drive.appdata';

/// A message that is safe to show to the user.
class DriveException implements Exception {
  const DriveException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DriveBackup {
  const DriveBackup({
    required this.id,
    required this.name,
    required this.modified,
    required this.sizeBytes,
  });

  final String id;
  final String name;
  final DateTime modified;
  final int sizeBytes;
}

/// Everything the app needs from Google Drive. A seam so tests need no
/// network and no Google account.
abstract interface class DriveGateway {
  /// "Google Drive" / "OneDrive": shown in the UI.
  String get cloudName;

  /// Where setup is explained when [isConfigured] is false.
  String get setupDoc;

  /// False when the build has no OAuth client ID or the platform is not
  /// supported yet. The UI then explains how to set it up.
  bool get isConfigured;

  /// Email of the signed-in account, or null. Never shows UI.
  Future<String?> signedInEmail();

  /// Shows the Google account picker and asks for Drive app-data access.
  Future<String> signIn();

  Future<void> signOut();

  Future<DriveBackup> upload(String name, String json);

  /// Newest first.
  Future<List<DriveBackup>> list();

  Future<String> download(String id);

  Future<void> delete(String id);
}

class GoogleDriveGateway implements DriveGateway {
  GoogleDriveGateway({String? serverClientId})
    : _serverClientId = (serverClientId?.isNotEmpty ?? false)
          ? serverClientId!
          : googleServerClientId;

  final String _serverClientId;
  bool _initialized = false;

  @override
  String get cloudName => 'Google Drive';

  @override
  String get setupDoc => 'docs/google-drive-setup.md';
  GoogleSignInAccount? _account;

  // Android only for now: iOS needs its own OAuth client + Info.plist setup.
  @override
  bool get isConfigured =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _serverClientId.isNotEmpty;

  Future<void> _init() async {
    if (_initialized) return;
    await ensureGoogleSignInReady(_serverClientId);
    _initialized = true;
  }

  @override
  Future<String?> signedInEmail() async {
    if (!isConfigured) return null;
    try {
      await _init();
      _account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      return _account?.email;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String> signIn() async {
    if (!isConfigured) {
      throw const DriveException(
        'Google Drive is not set up in this build. '
        'See docs/google-drive-setup.md.',
      );
    }
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [driveAppDataScope],
      );
      // Authentication and authorization are separate steps in v7.
      await account.authorizationClient.authorizeScopes(const [
        driveAppDataScope,
      ]);
      _account = account;
      return account.email;
    } on GoogleSignInException catch (e) {
      throw DriveException(_describe(e));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } finally {
      _account = null;
    }
  }

  String _describe(GoogleSignInException e) => switch (e.code) {
    GoogleSignInExceptionCode.canceled =>
      'Sign-in was cancelled. If you did not cancel it, the OAuth setup '
          'may be wrong (see docs/google-drive-setup.md).',
    GoogleSignInExceptionCode.clientConfigurationError ||
    GoogleSignInExceptionCode.providerConfigurationError =>
      'Google sign-in is not configured correctly for this build '
          '(package name, SHA-1 or client ID). See docs/google-drive-setup.md.',
    GoogleSignInExceptionCode.interrupted =>
      'Sign-in was interrupted. Please try again.',
    _ => 'Google sign-in failed: ${e.description ?? e.code.name}',
  };

  // -------------------------------------------------------------- Drive API

  Future<T> _withApi<T>(Future<T> Function(drive.DriveApi api) body) async {
    final account = _account ?? await _restore();
    if (account == null) {
      throw const DriveException('Sign in to Google first.');
    }
    final http.Client client;
    try {
      final headers = await account.authorizationClient.authorizationHeaders(
        const [driveAppDataScope],
        promptIfNecessary: true,
      );
      if (headers == null) {
        throw const DriveException('Drive access was not granted.');
      }
      client = _HeaderClient(headers);
    } on GoogleSignInException catch (e) {
      throw DriveException(_describe(e));
    }
    try {
      return await body(drive.DriveApi(client));
    } on drive.DetailedApiRequestError catch (e) {
      throw DriveException(_describeApi(e));
    } on http.ClientException {
      throw const DriveException('No connection to Google Drive.');
    } finally {
      client.close();
    }
  }

  Future<GoogleSignInAccount?> _restore() async {
    await _init();
    return _account = await GoogleSignIn.instance
        .attemptLightweightAuthentication();
  }

  String _describeApi(drive.DetailedApiRequestError e) {
    if (e.status == 401) {
      return 'Google Drive access expired. Sign out and in again.';
    }
    if (e.status == 403) {
      return 'Google Drive refused access. Check that the Drive API is '
          'enabled for your Google Cloud project, or that there is free '
          'storage space.';
    }
    return 'Google Drive error (${e.status}): ${e.message ?? 'unknown'}';
  }

  static const _fields = 'id,name,modifiedTime,size';

  DriveBackup _toBackup(drive.File f) => DriveBackup(
    id: f.id!,
    name: f.name ?? '',
    modified: f.modifiedTime ?? DateTime.fromMillisecondsSinceEpoch(0),
    sizeBytes: int.tryParse(f.size ?? '') ?? 0,
  );

  @override
  Future<DriveBackup> upload(String name, String json) {
    return _withApi((api) async {
      final bytes = Uint8List.fromList(utf8.encode(json));
      final created = await api.files.create(
        drive.File(
          name: name,
          mimeType: 'application/json',
          parents: const ['appDataFolder'],
        ),
        uploadMedia: drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        ),
        $fields: _fields,
      );
      return _toBackup(created);
    });
  }

  @override
  Future<List<DriveBackup>> list() {
    return _withApi((api) async {
      final result = await api.files.list(
        spaces: 'appDataFolder',
        orderBy: 'modifiedTime desc',
        pageSize: 100,
        $fields: 'files($_fields)',
      );
      return [
        for (final f in result.files ?? const <drive.File>[])
          if (f.id != null) _toBackup(f),
      ];
    });
  }

  @override
  Future<String> download(String id) {
    return _withApi((api) async {
      final media = await api.files.get(
        id,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;
      return utf8.decodeStream(media.stream);
    });
  }

  @override
  Future<void> delete(String id) => _withApi((api) => api.files.delete(id));
}

/// Adds the Google auth headers to every request.
class _HeaderClient extends http.BaseClient {
  _HeaderClient(this._headers);

  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
