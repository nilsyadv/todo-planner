import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../auth/data/auth_gateway.dart'
    show decodeJwtClaims, microsoftClientId, microsoftRedirectUri;
import 'drive_gateway.dart';

/// Tokens for Microsoft Graph. Kept in secure storage (encrypted at rest).
class OneDriveTokens {
  const OneDriveTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.email,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String email;

  Map<String, String> toJson() => {
    'access': accessToken,
    'refresh': refreshToken,
    'expires': expiresAt.toUtc().toIso8601String(),
    'email': email,
  };

  static OneDriveTokens? fromJson(Object? j) {
    if (j is! Map) return null;
    final expires = DateTime.tryParse('${j['expires']}');
    if (expires == null || j['refresh'] == null) return null;
    return OneDriveTokens(
      accessToken: '${j['access']}',
      refreshToken: '${j['refresh']}',
      expiresAt: expires,
      email: '${j['email'] ?? ''}',
    );
  }
}

abstract interface class OneDriveTokenStore {
  Future<OneDriveTokens?> load();
  Future<void> save(OneDriveTokens? tokens);
}

class SecureOneDriveTokenStore implements OneDriveTokenStore {
  SecureOneDriveTokenStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'onedrive.tokens';
  final FlutterSecureStorage _storage;

  @override
  Future<OneDriveTokens?> load() async {
    try {
      final raw = await _storage.read(key: _key);
      return raw == null ? null : OneDriveTokens.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(OneDriveTokens? tokens) async {
    try {
      if (tokens == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: jsonEncode(tokens.toJson()));
      }
    } catch (e) {
      debugPrint('Could not save OneDrive tokens: $e');
    }
  }
}

/// The Microsoft sign-in step. A seam: tests use a fake.
abstract interface class MicrosoftTokenClient {
  /// Shows Microsoft's sign-in and asks for OneDrive app-folder access.
  Future<OneDriveTokens> signIn();

  Future<OneDriveTokens> refresh(String refreshToken, String email);
}

class AppAuthMicrosoftClient implements MicrosoftTokenClient {
  AppAuthMicrosoftClient({String? clientId})
    : _clientId = clientId ?? microsoftClientId;

  static const scopes = [
    'openid',
    'profile',
    'email',
    'offline_access',
    // Only the app's own folder (Apps/<app name>) in the user's OneDrive.
    'Files.ReadWrite.AppFolder',
  ];
  static const _discovery =
      'https://login.microsoftonline.com/common/v2.0/.well-known/openid-configuration';

  final String _clientId;
  final _appAuth = const FlutterAppAuth();

  OneDriveTokens _from(
    String? access,
    String? refresh,
    DateTime? expires,
    String? idToken,
    String fallbackRefresh,
    String fallbackEmail,
  ) {
    final claims = decodeJwtClaims(idToken);
    final email =
        (claims['email'] ?? claims['preferred_username'] ?? fallbackEmail)
            as String;
    return OneDriveTokens(
      accessToken: access ?? '',
      refreshToken: refresh ?? fallbackRefresh,
      expiresAt: expires ?? DateTime.now().add(const Duration(minutes: 50)),
      email: email,
    );
  }

  @override
  Future<OneDriveTokens> signIn() async {
    try {
      final r = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          _clientId,
          microsoftRedirectUri,
          discoveryUrl: _discovery,
          scopes: scopes,
        ),
      );
      return _from(
        r.accessToken,
        r.refreshToken,
        r.accessTokenExpirationDateTime,
        r.idToken,
        '',
        '',
      );
    } on FlutterAppAuthUserCancelledException {
      throw const DriveException('Sign-in was cancelled.');
    } catch (e) {
      throw DriveException('Microsoft sign-in failed: $e');
    }
  }

  @override
  Future<OneDriveTokens> refresh(String refreshToken, String email) async {
    try {
      final r = await _appAuth.token(
        TokenRequest(
          _clientId,
          microsoftRedirectUri,
          discoveryUrl: _discovery,
          refreshToken: refreshToken,
          scopes: scopes,
        ),
      );
      return _from(
        r.accessToken,
        r.refreshToken,
        r.accessTokenExpirationDateTime,
        r.idToken,
        refreshToken,
        email,
      );
    } catch (_) {
      throw const DriveException(
        'OneDrive access expired. Sign out and in again.',
      );
    }
  }
}

/// Backups in the user's OneDrive, in the app's own folder
/// (`Apps/<app>`, scope `Files.ReadWrite.AppFolder`) through Microsoft Graph.
class OneDriveGateway implements DriveGateway {
  OneDriveGateway({
    MicrosoftTokenClient? auth,
    OneDriveTokenStore? tokens,
    http.Client? client,
    String? clientId,
    DateTime Function()? clock,
  }) : _auth =
           auth ??
           AppAuthMicrosoftClient(
             clientId: (clientId?.isNotEmpty ?? false) ? clientId : null,
           ),
       _store = tokens ?? SecureOneDriveTokenStore(),
       _client = client ?? http.Client(),
       _clientId = (clientId?.isNotEmpty ?? false)
           ? clientId!
           : microsoftClientId,
       _now = clock ?? DateTime.now;

  final MicrosoftTokenClient _auth;
  final OneDriveTokenStore _store;
  final http.Client _client;
  final String _clientId;
  final DateTime Function() _now;

  static const _graph = 'https://graph.microsoft.com/v1.0';
  static const _fields = 'id,name,lastModifiedDateTime,size';

  @override
  String get cloudName => 'OneDrive';

  @override
  String get setupDoc => 'docs/sign-in-setup.md';

  @override
  bool get isConfigured =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _clientId.isNotEmpty;

  @override
  Future<String?> signedInEmail() async {
    final t = await _store.load();
    return t == null || t.refreshToken.isEmpty ? null : t.email;
  }

  @override
  Future<String> signIn() async {
    if (!isConfigured) {
      throw const DriveException(
        'OneDrive is not set up in this build. See docs/sign-in-setup.md.',
      );
    }
    final tokens = await _auth.signIn();
    if (tokens.refreshToken.isEmpty) {
      throw const DriveException(
        'Microsoft did not allow offline access. Please try again.',
      );
    }
    await _store.save(tokens);
    return tokens.email;
  }

  @override
  Future<void> signOut() => _store.save(null);

  Future<String> _accessToken() async {
    var t = await _store.load();
    if (t == null) throw const DriveException('Sign in to Microsoft first.');
    if (t.expiresAt.isBefore(_now().add(const Duration(minutes: 1)))) {
      t = await _auth.refresh(t.refreshToken, t.email);
      await _store.save(t);
    }
    return t.accessToken;
  }

  Future<http.Response> _call(
    String method,
    String url, {
    String? body,
    bool auth = true,
  }) async {
    final headers = <String, String>{
      if (auth) 'Authorization': 'Bearer ${await _accessToken()}',
      if (body != null) 'Content-Type': 'application/json',
    };
    final request = http.Request(method, Uri.parse(url))
      ..headers.addAll(headers);
    if (body != null) request.bodyBytes = utf8.encode(body);
    final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request));
    } on http.ClientException {
      throw const DriveException('No connection to OneDrive.');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    throw DriveException(switch (response.statusCode) {
      401 => 'OneDrive access expired. Sign out and in again.',
      403 =>
        'OneDrive refused access. Check that the account has free storage '
            'and that the app registration allows Files.ReadWrite.AppFolder.',
      507 => 'Your OneDrive is full.',
      final s => 'OneDrive error ($s).',
    });
  }

  DriveBackup _toBackup(Map<String, dynamic> j) => DriveBackup(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    modified:
        DateTime.tryParse('${j['lastModifiedDateTime']}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    sizeBytes: (j['size'] as num?)?.toInt() ?? 0,
  );

  @override
  Future<DriveBackup> upload(String name, String json) async {
    final r = await _call(
      'PUT',
      '$_graph/me/drive/special/approot:/${Uri.encodeComponent(name)}:/content',
      body: json,
    );
    return _toBackup(jsonDecode(r.body) as Map<String, dynamic>);
  }

  @override
  Future<List<DriveBackup>> list() async {
    final r = await _call(
      'GET',
      '$_graph/me/drive/special/approot/children'
          '?\$select=$_fields&\$top=200',
    );
    final items = (jsonDecode(r.body) as Map<String, dynamic>)['value'];
    final all = [
      for (final i in (items as List? ?? const []))
        if (i is Map && i['id'] != null)
          _toBackup(Map<String, dynamic>.from(i)),
    ]..sort((a, b) => b.modified.compareTo(a.modified));
    return all;
  }

  @override
  Future<String> download(String id) async {
    // The item carries a short-lived, pre-authorized download link.
    final meta = await _call(
      'GET',
      '$_graph/me/drive/items/$id?\$select=id,@microsoft.graph.downloadUrl',
    );
    final url =
        (jsonDecode(meta.body)
                as Map<String, dynamic>)['@microsoft.graph.downloadUrl']
            as String?;
    if (url == null) throw const DriveException('OneDrive file not found.');
    final r = await _call('GET', url, auth: false);
    return utf8.decode(r.bodyBytes);
  }

  @override
  Future<void> delete(String id) async {
    await _call('DELETE', '$_graph/me/drive/items/$id');
  }
}
