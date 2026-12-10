import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../../auth/data/google_account_picker.dart';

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
  /// [accountEmail] is the Google account the person signed in to the app
  /// with: backups always go to that account's Drive, so nothing here ever
  /// asks them to sign in again.
  GoogleDriveGateway({
    String? serverClientId,
    String? Function()? accountEmail,
    GoogleAccountPicker? tokens,
  }) : _serverClientId = (serverClientId?.isNotEmpty ?? false)
           ? serverClientId!
           : googleServerClientId,
       // ignore: prefer_initializing_formals
       _accountEmail = accountEmail,
       _tokens = tokens ?? ChannelGoogleAccountPicker();

  final String _serverClientId;
  final String? Function()? _accountEmail;
  final GoogleAccountPicker _tokens;
  String? _lastToken;

  @override
  String get cloudName => 'Google Drive';

  @override
  String get setupDoc => 'docs/google-drive-setup.md';

  // Android only for now: iOS needs its own OAuth client + Info.plist setup.
  @override
  bool get isConfigured =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _serverClientId.isNotEmpty;

  /// The app's Google account, or null when the person did not sign in with
  /// Google. Never shows anything.
  @override
  Future<String?> signedInEmail() async {
    if (!isConfigured) return null;
    final email = _accountEmail?.call();
    return (email == null || email.isEmpty) ? null : email;
  }

  /// Nothing to ask: the account is the one the app was signed in with. This
  /// only makes sure Drive access works (Google may show its one-time
  /// "allow access" screen the very first time).
  @override
  Future<String> signIn() async {
    if (!isConfigured) {
      throw const DriveException(
        'Google Drive is not set up in this build. '
        'See docs/google-drive-setup.md.',
      );
    }
    final email = await signedInEmail();
    if (email == null) {
      throw const DriveException(
        'Backup to Google Drive needs a Google account. Sign in with Google.',
      );
    }
    await _token(email);
    return email;
  }

  /// The app's own sign-out ends the Google session; nothing to do here.
  @override
  Future<void> signOut() async {
    _lastToken = null;
  }

  Future<String> _token(String email, {bool fresh = false}) async {
    if (fresh && _lastToken != null) {
      await _tokens.clearToken(_lastToken!);
      _lastToken = null;
    }
    final token = await _tokens.accessToken(email, const [driveAppDataScope]);
    if (token == null) {
      throw const DriveException(
        'Google Drive access was not allowed. Open Backup & restore and try '
        'again, then choose Allow.',
      );
    }
    return _lastToken = token;
  }

  // -------------------------------------------------------------- Drive API

  Future<T> _withApi<T>(
    Future<T> Function(drive.DriveApi api) body, {
    bool retried = false,
  }) async {
    final email = await signedInEmail();
    if (email == null) {
      throw const DriveException(
        'Backup to Google Drive needs a Google account. Sign in with Google.',
      );
    }
    final token = await _token(email, fresh: retried);
    final client = _HeaderClient({'Authorization': 'Bearer $token'});
    try {
      return await body(drive.DriveApi(client));
    } on drive.DetailedApiRequestError catch (e) {
      // An expired token: get a fresh one once.
      if (e.status == 401 && !retried) {
        client.close();
        return _withApi(body, retried: true);
      }
      throw DriveException(_describeApi(e));
    } on http.ClientException {
      throw const DriveException('No connection to Google Drive.');
    } finally {
      client.close();
    }
  }

  String _describeApi(drive.DetailedApiRequestError e) {
    if (e.status == 401) {
      return 'Google Drive access expired. Please try again.';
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
