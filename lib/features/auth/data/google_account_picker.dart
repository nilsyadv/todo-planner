import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/account.dart';

/// Android's own Google-account chooser: lists the Google accounts on this
/// device and returns the chosen address. Needs no Google Cloud project, but
/// it only tells us which account was picked; it does not prove the person
/// knows its password, so it is a convenient identity, not a security check.
abstract interface class GoogleAccountPicker {
  /// The chosen email, or null when the person cancelled.
  Future<String?> pick();

  /// An access token for [email] with the given OAuth [scopes], from Google
  /// Play services (Google may show an approval screen first). Null when the
  /// person declines or it is not available: the caller carries on without.
  Future<String?> accessToken(String email, List<String> scopes);

  /// Forgets a token Google rejected, so the next request gets a new one.
  Future<void> clearToken(String token);
}

class ChannelGoogleAccountPicker implements GoogleAccountPicker {
  static const _channel = MethodChannel('planner/accounts');

  @override
  Future<String?> accessToken(String email, List<String> scopes) async {
    try {
      return await _channel
          .invokeMethod<String>('googleAccessToken', {
            'account': email,
            'scopes': scopes,
          })
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      debugPrint('No Google access token: $e');
      return null;
    }
  }

  @override
  Future<void> clearToken(String token) async {
    try {
      await _channel.invokeMethod<void>('clearGoogleToken', {'token': token});
    } catch (e) {
      debugPrint('Could not clear the Google token: $e');
    }
  }

  @override
  Future<String?> pick() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw const AuthException(
        'Google account sign-in is only available on Android. Use your email '
        'instead.',
      );
    }
    try {
      return await _channel.invokeMethod<String>('pickGoogleAccount');
    } on PlatformException catch (e) {
      throw AuthException(
        'Could not open the Google account list${e.message == null ? '' : ' (${e.message})'}. '
        'Use your email instead.',
      );
    } on MissingPluginException {
      throw const AuthException(
        'Google account sign-in is not available here. Use your email instead.',
      );
    }
  }
}
