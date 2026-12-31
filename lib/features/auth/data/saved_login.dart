import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// The phone's own lock: fingerprint / face, or the screen-lock pattern, PIN
/// or password. A seam: tests use a fake.
abstract interface class DeviceLock {
  /// True when this device has a screen lock or a biometric set up.
  Future<bool> isAvailable();

  /// Asks the person to unlock. False when cancelled or failed.
  Future<bool> unlock(String reason);
}

class LocalAuthDeviceLock implements DeviceLock {
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      debugPrint('Device lock check failed: $e');
      return false;
    }
  }

  @override
  Future<bool> unlock(String reason) async {
    try {
      // biometricOnly: false lets the pattern / PIN / password stand in for
      // the fingerprint.
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
    } catch (e) {
      debugPrint('Device unlock failed: $e');
      return false;
    }
  }
}

/// An email login kept on this device for quick unlock. Only the address is
/// stored: the device lock is the authentication factor, and the account's own
/// credential already lives on this device, so the password is never kept.
class SavedLogin {
  const SavedLogin({required this.email});

  final String email;
}

/// Where the saved login lives.
abstract interface class SavedLoginStore {
  Future<SavedLogin?> read();
  Future<void> save(SavedLogin login);
  Future<void> clear();
}

/// Encrypted with the Android Keystore (flutter_secure_storage).
class SecureSavedLoginStore implements SavedLoginStore {
  SecureSavedLoginStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'auth.saved_login';
  final FlutterSecureStorage _storage;

  @override
  Future<SavedLogin?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return null;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final email = m['email'];
      if (email is! String) return null;
      return SavedLogin(email: email);
    } catch (e) {
      debugPrint('Could not read the saved login: $e');
      return null;
    }
  }

  @override
  Future<void> save(SavedLogin login) =>
      _storage.write(key: _key, value: jsonEncode({'email': login.email}));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final deviceLockProvider = Provider<DeviceLock>((ref) => LocalAuthDeviceLock());

final savedLoginStoreProvider = Provider<SavedLoginStore>(
  (ref) => SecureSavedLoginStore(),
);
