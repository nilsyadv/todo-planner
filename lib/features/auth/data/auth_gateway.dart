import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../../backup/data/drive_gateway.dart'
    show ensureGoogleSignInReady, googleServerClientId;
import '../../../core/platform/user_media.dart';
import '../domain/account.dart';
import 'google_account_picker.dart';
import 'profile_fetch.dart';

/// Microsoft Entra (Azure AD) application (client) ID, passed at build time:
/// `--dart-define=MS_CLIENT_ID=xxxxxxxx-xxxx-...`. Not a secret.
/// See docs/sign-in-setup.md.
const microsoftClientId = String.fromEnvironment('MS_CLIENT_ID');

/// Redirect scheme registered in the manifest (`appAuthRedirectScheme`) and in
/// the Azure app registration as `todoplanner://auth`. (Android package ids may
/// contain `_`, URI schemes may not, so this differs from the package id.)
const microsoftRedirectUri = 'todoplanner://auth';

/// Sign-in with Google or Microsoft. A seam: tests use a fake.
abstract interface class AuthGateway {
  bool isConfigured(AuthProvider provider);

  /// Shows the provider's own sign-in page. Throws [AuthException] with a
  /// readable message (including "cancelled").
  Future<Account> signIn(AuthProvider provider);

  Future<void> signOut(AuthProvider provider);
}

class SocialAuthGateway implements AuthGateway {
  SocialAuthGateway({
    String? googleClientId,
    String? microsoftId,
    UserMediaGateway? media,
    GoogleAccountPicker? picker,
    http.Client? client,
  }) : _picker = picker ?? ChannelGoogleAccountPicker(),
       _googleClientId = googleClientId ?? googleServerClientId,
       _microsoftId = microsoftId ?? microsoftClientId,
       _media = media ?? FileUserMediaGateway(),
       // ignore: prefer_initializing_formals
       _client = client;

  final GoogleAccountPicker _picker;

  /// Tests pass a fake; null = a fresh client per call.
  final http.Client? _client;
  final String _googleClientId;
  final String _microsoftId;
  final UserMediaGateway _media;
  final _appAuth = const FlutterAppAuth();

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  bool isConfigured(AuthProvider p) => switch (p) {
    AuthProvider.google => _android && _googleClientId.isNotEmpty,
    AuthProvider.microsoft => _android && _microsoftId.isNotEmpty,
    AuthProvider.email || AuthProvider.local => false,
  };

  @override
  Future<Account> signIn(AuthProvider p) => switch (p) {
    AuthProvider.google => _google(),
    AuthProvider.microsoft => _microsoft(),
    AuthProvider.email ||
    AuthProvider.local => throw const AuthException('Not available.'),
  };

  @override
  Future<void> signOut(AuthProvider p) async {
    if (p == AuthProvider.google && isConfigured(p)) {
      try {
        await ensureGoogleSignInReady(_googleClientId);
        await GoogleSignIn.instance.signOut();
      } catch (e) {
        debugPrint('Google sign-out: $e');
      }
    }
    // Microsoft: the app keeps no tokens, nothing to revoke on the device.
  }

  /// Saves a profile picture on the device; null when there is none.
  Future<String?> _download(
    Uri uri,
    Map<String, String> headers,
    String owner,
  ) async {
    try {
      final r =
          await (_client?.get(uri, headers: headers) ??
              http.get(uri, headers: headers));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      return await _media.saveBytes('avatar-$owner', r.bodyBytes);
    } catch (e) {
      debugPrint('Profile picture not available: $e');
      return null;
    }
  }

  /// The account picked on the phone, enriched from Google when the person
  /// allows it: name and photo first, then (separately, because Google treats
  /// them as more sensitive) birthday and gender. Every step is optional.
  Future<Account> _googleFromDevice(String email) async {
    var info = const ProfileInfo();

    // 1. Basic profile: name, photo.
    final basic = await _picker.accessToken(email, const [
      'https://www.googleapis.com/auth/userinfo.profile',
      'https://www.googleapis.com/auth/userinfo.email',
    ]);
    if (basic != null) {
      info = await fetchGoogleUserInfo({
        'Authorization': 'Bearer $basic',
      }, client: _client);
    }

    // 2. Birthday and gender (People API).
    final extra = await _picker.accessToken(email, const [
      'https://www.googleapis.com/auth/user.birthday.read',
      'https://www.googleapis.com/auth/user.gender.read',
    ]);
    if (extra != null) {
      final more = await fetchGoogleProfile({
        'Authorization': 'Bearer $extra',
      }, client: _client);
      info = ProfileInfo(
        name: info.name ?? more.name,
        photoUrl: info.photoUrl ?? more.photoUrl,
        birthday: more.birthday,
        gender: more.gender,
      );
    }

    final tenant = Account(
      provider: AuthProvider.google,
      email: email,
      name: '',
    ).tenantKey;
    final photoPath = info.photoUrl == null
        ? null
        : await _download(Uri.parse(info.photoUrl!), const {}, tenant);
    return Account(
      provider: AuthProvider.google,
      email: email,
      name: (info.name?.isNotEmpty ?? false)
          ? info.name!
          : Account.nameFromEmail(email),
      photoUrl: info.photoUrl,
      photoPath: photoPath,
      birthday: info.birthday,
      gender: info.gender,
    );
  }

  Future<Account> _google() async {
    if (!isConfigured(AuthProvider.google)) {
      // No Google Cloud client in this build: use Android's account picker.
      final email = (await _picker.pick())?.trim().toLowerCase();
      if (email == null || email.isEmpty) {
        throw const AuthException('Sign-in was cancelled.');
      }
      return _googleFromDevice(email);
    }
    try {
      await ensureGoogleSignInReady(_googleClientId);
      final a = await GoogleSignIn.instance.authenticate();
      // First screen: basic profile plus the app's hidden Drive folder (so
      // backup works without asking again).
      var info = const ProfileInfo();
      const scopes = [
        'https://www.googleapis.com/auth/userinfo.profile',
        'https://www.googleapis.com/auth/drive.appdata',
      ];
      // Access is required, not best effort: Google refuses accounts that
      // are not allowed for this app (for example not a test user while the
      // consent screen is in Testing), and backup needs the Drive folder.
      Map<String, String>? headers;
      try {
        final client = a.authorizationClient;
        headers =
            await client.authorizationHeaders(scopes) ??
            await client.authorizationHeaders(scopes, promptIfNecessary: true);
      } catch (e) {
        debugPrint('Google access was refused: $e');
      }
      if (headers == null) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
        throw const AuthException(
          'Google did not allow this account to use the app. Pick an '
          'account that is allowed, and accept the access request.',
        );
      }
      try {
        // Second screen: birthday and gender. Kept apart from the first one,
        // so declining it still signs the person in.
        final client = a.authorizationClient;
        info = await fetchGoogleDetails(
          headers,
          askMore: () async =>
              await client.authorizationHeaders(googleDetailScopes) ??
              await client.authorizationHeaders(
                googleDetailScopes,
                promptIfNecessary: true,
              ),
          client: _client,
        );
      } catch (e) {
        debugPrint('Google profile details not available: $e');
      }
      final photoUrl = a.photoUrl ?? info.photoUrl;
      // Keep a copy on the device so the picture also shows offline.
      final photoPath = photoUrl == null
          ? null
          : await _download(
              Uri.parse(photoUrl),
              const {},
              Account(
                provider: AuthProvider.google,
                email: a.email,
                name: '',
              ).tenantKey,
            );
      return Account(
        provider: AuthProvider.google,
        email: a.email,
        name: (a.displayName?.isNotEmpty ?? false)
            ? a.displayName!
            : (info.name ?? ''),
        photoUrl: photoUrl,
        photoPath: photoPath,
        birthday: info.birthday,
        gender: info.gender,
      );
    } on GoogleSignInException catch (e) {
      throw AuthException(switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          'Sign-in was cancelled. If you did not cancel it, the Google setup '
              'may be wrong (see docs/sign-in-setup.md).',
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in is not configured correctly (package name, SHA-1 or '
              'client ID). See docs/sign-in-setup.md.',
        _ => 'Google sign-in failed: ${e.description ?? e.code.name}',
      });
    }
  }

  Future<Account> _microsoft() async {
    if (!isConfigured(AuthProvider.microsoft)) {
      throw const AuthException(
        'Microsoft sign-in is not available in this build yet.',
      );
    }
    try {
      final r = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          _microsoftId,
          microsoftRedirectUri,
          discoveryUrl: 'https://login.microsoftonline.com/common/v2.0/.well-known/openid-configuration',
          scopes: const [
            'openid',
            'profile',
            'email',
            'offline_access',
            'User.Read',
          ],
        ),
      );
      final claims = decodeJwtClaims(r.idToken);
      final email =
          (claims['email'] ?? claims['preferred_username'] ?? '') as String;
      final info = r.accessToken == null
          ? const ProfileInfo()
          : await fetchGraphProfile(r.accessToken!);
      // Graph serves the profile picture only with the access token.
      final photoPath = r.accessToken == null
          ? null
          : await _download(
              Uri.parse('https://graph.microsoft.com/v1.0/me/photo/\$value'),
              {'Authorization': 'Bearer ${r.accessToken}'},
              Account(
                provider: AuthProvider.microsoft,
                email: email,
                name: '',
              ).tenantKey,
            );
      return Account(
        provider: AuthProvider.microsoft,
        email: email,
        name: ((claims['name'] ?? '') as String).isNotEmpty
            ? claims['name'] as String
            : (info.name ?? ''),
        photoPath: photoPath,
        birthday: info.birthday,
      );
    } on FlutterAppAuthUserCancelledException {
      throw const AuthException('Sign-in was cancelled.');
    } catch (e) {
      throw AuthException('Microsoft sign-in failed. Please try again. ($e)');
    }
  }
}

/// The claims of a JWT (not verified: only used to show a name and email the
/// provider just handed us over TLS).
Map<String, dynamic> decodeJwtClaims(String? jwt) {
  try {
    final parts = jwt?.split('.') ?? const [];
    if (parts.length < 2) return const {};
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final m = jsonDecode(payload);
    return m is Map<String, dynamic> ? m : const {};
  } catch (_) {
    return const {};
  }
}
