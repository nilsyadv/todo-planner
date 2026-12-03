import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/account.dart';

/// What is kept for one email account: never the password, only a salted,
/// slow hash of it.
class EmailCredential {
  const EmailCredential({
    required this.name,
    required this.salt,
    required this.hash,
    required this.iterations,
    this.resetSalt,
    this.resetHash,
    this.resetExpiresMs,
    this.resetPending = false,
  });

  final String name;
  final String salt; // base64
  final String hash; // base64
  final int iterations;

  /// A temporary password (emailed after "Forgot password?"): its own salt and
  /// hash, valid until [resetExpiresMs]. The normal password keeps working.
  final String? resetSalt;
  final String? resetHash;
  final int? resetExpiresMs;

  /// The person logged in with the temporary password and has not chosen a
  /// new one yet: the app insists on it.
  final bool resetPending;

  EmailCredential copyWith({
    String? name,
    String? salt,
    String? hash,
    int? iterations,
    String? resetSalt,
    String? resetHash,
    int? resetExpiresMs,
    bool clearReset = false,
    bool? resetPending,
  }) => EmailCredential(
    name: name ?? this.name,
    salt: salt ?? this.salt,
    hash: hash ?? this.hash,
    iterations: iterations ?? this.iterations,
    resetSalt: clearReset ? null : (resetSalt ?? this.resetSalt),
    resetHash: clearReset ? null : (resetHash ?? this.resetHash),
    resetExpiresMs: clearReset ? null : (resetExpiresMs ?? this.resetExpiresMs),
    resetPending: clearReset ? false : (resetPending ?? this.resetPending),
  );

  /// Same credential without the (spent) temporary password.
  EmailCredential copyWithoutTemp() => EmailCredential(
    name: name,
    salt: salt,
    hash: hash,
    iterations: iterations,
    resetPending: resetPending,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'salt': salt,
    'hash': hash,
    'iterations': iterations,
    'resetSalt': ?resetSalt,
    'resetHash': ?resetHash,
    'resetExpiresMs': ?resetExpiresMs,
    if (resetPending) 'resetPending': true,
  };

  static EmailCredential? fromJson(Object? j) {
    if (j is! Map) return null;
    if (j['salt'] is! String || j['hash'] is! String) return null;
    return EmailCredential(
      name: '${j['name'] ?? ''}',
      salt: j['salt'] as String,
      hash: j['hash'] as String,
      iterations: (j['iterations'] as num?)?.toInt() ?? 20000,
      resetSalt: j['resetSalt'] as String?,
      resetHash: j['resetHash'] as String?,
      resetExpiresMs: (j['resetExpiresMs'] as num?)?.toInt(),
      resetPending: j['resetPending'] == true,
    );
  }
}

abstract interface class EmailCredentialStore {
  Future<EmailCredential?> read(String email);
  Future<void> write(String email, EmailCredential credential);
}

/// Encrypted at rest (Android Keystore) through flutter_secure_storage.
class SecureEmailCredentialStore implements EmailCredentialStore {
  SecureEmailCredentialStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  String _key(String email) => 'auth.email.$email';

  @override
  Future<EmailCredential?> read(String email) async {
    try {
      final raw = await _storage.read(key: _key(email));
      return raw == null ? null : EmailCredential.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Could not read the email account: $e');
      return null;
    }
  }

  @override
  Future<void> write(String email, EmailCredential c) =>
      _storage.write(key: _key(email), value: jsonEncode(c.toJson()));
}

/// Email + password accounts that live on this device. They need no setup and
/// no server, so they always work; the price is that they are not shared
/// between devices and a forgotten password cannot be reset.
class EmailAuthService {
  EmailAuthService(
    this._store, {
    Random? random,
    this.iterations = 20000,
    DateTime Function()? clock,
  }) : _random = random ?? Random.secure(),
       _now = clock ?? DateTime.now;

  final EmailCredentialStore _store;
  final Random _random;
  final int iterations;
  final DateTime Function() _now;

  static const minPasswordLength = 8;
  static const _maxFailures = 5;
  static const _lockFor = Duration(seconds: 30);

  final _failures = <String, int>{};
  final _lockedUntil = <String, DateTime>{};

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// Lower-case, trimmed; throws a readable [AuthException] when invalid.
  static String normalizeEmail(String raw) {
    final email = raw.trim().toLowerCase();
    if (!_emailPattern.hasMatch(email)) {
      throw const AuthException('Enter a valid email address.');
    }
    return email;
  }

  Future<Account> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final address = normalizeEmail(email);
    if (password.length < minPasswordLength) {
      throw const AuthException(
        'Use at least $minPasswordLength characters for the password.',
      );
    }
    if (await _store.read(address) != null) {
      throw const AuthException(
        'This email already has an account. Log in instead.',
      );
    }
    final salt = Uint8List.fromList([
      for (var i = 0; i < 16; i++) _random.nextInt(256),
    ]);
    final hash = _hash(password, salt, iterations);
    await _store.write(
      address,
      EmailCredential(
        name: name.trim(),
        salt: base64Encode(salt),
        hash: base64Encode(hash),
        iterations: iterations,
      ),
    );
    return Account(
      provider: AuthProvider.email,
      email: address,
      name: name.trim(),
    );
  }

  Future<Account> logIn({
    required String email,
    required String password,
  }) async {
    final address = normalizeEmail(email);
    final until = _lockedUntil[address];
    if (until != null && _now().isBefore(until)) {
      final secs = until.difference(_now()).inSeconds + 1;
      throw AuthException('Too many wrong tries. Wait $secs seconds.');
    }
    final cred = await _store.read(address);
    if (cred == null) {
      throw const AuthException(
        'There is no account with this email on this device yet.',
        code: AuthException.noAccount,
      );
    }
    final expected = base64Decode(cred.hash);
    final actual = _hash(password, base64Decode(cred.salt), cred.iterations);
    var usedTemporary = false;
    var ok = _sameBytes(expected, actual);
    if (!ok && _tempValid(cred)) {
      final tmp = _hash(
        password,
        base64Decode(cred.resetSalt!),
        cred.iterations,
      );
      ok = _sameBytes(base64Decode(cred.resetHash!), tmp);
      usedTemporary = ok;
    }
    if (!ok) {
      final n = (_failures[address] ?? 0) + 1;
      _failures[address] = n;
      if (n >= _maxFailures) {
        _failures[address] = 0;
        _lockedUntil[address] = _now().add(_lockFor);
      }
      throw const AuthException('Wrong password.');
    }
    _failures.remove(address);
    _lockedUntil.remove(address);
    if (usedTemporary) {
      // One use: the temporary password is spent, a new password is required.
      await _store.write(
        address,
        cred
            .copyWith(
              resetSalt: null,
              resetHash: null,
              resetExpiresMs: null,
              resetPending: true,
            )
            .copyWithoutTemp(),
      );
    }
    return Account(
      provider: AuthProvider.email,
      email: address,
      name: cred.name,
      needsPasswordReset: usedTemporary || cred.resetPending,
    );
  }

  bool _tempValid(EmailCredential c) =>
      c.resetHash != null &&
      c.resetSalt != null &&
      (c.resetExpiresMs ?? 0) > _now().millisecondsSinceEpoch;

  static const _tempAlphabet =
      'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';

  /// Starts a reset: makes a one-time temporary password (valid [validFor])
  /// and returns it for the mailer. Null when there is no such account (the
  /// screen says the same thing either way, so it does not reveal that).
  Future<String?> startReset(
    String email, {
    Duration validFor = const Duration(minutes: 30),
  }) async {
    final address = normalizeEmail(email);
    final cred = await _store.read(address);
    if (cred == null) return null;
    final temp = String.fromCharCodes([
      for (var i = 0; i < 10; i++)
        _tempAlphabet.codeUnitAt(_random.nextInt(_tempAlphabet.length)),
    ]);
    final salt = Uint8List.fromList([
      for (var i = 0; i < 16; i++) _random.nextInt(256),
    ]);
    await _store.write(
      address,
      cred.copyWith(
        resetSalt: base64Encode(salt),
        resetHash: base64Encode(_hash(temp, salt, cred.iterations)),
        resetExpiresMs: _now().add(validFor).millisecondsSinceEpoch,
      ),
    );
    return temp;
  }

  /// After a temporary-password login: choose the new password (no old one is
  /// asked). Only works while a reset is pending.
  Future<void> setPassword(String email, String newPassword) async {
    final address = normalizeEmail(email);
    _checkNew(newPassword);
    final cred = await _store.read(address);
    if (cred == null || !cred.resetPending) {
      throw const AuthException('There is no password reset in progress.');
    }
    await _store.write(address, _withPassword(cred, newPassword));
  }

  /// A normal change from Settings: the current password is required.
  Future<void> changePassword(
    String email, {
    required String current,
    required String newPassword,
  }) async {
    final address = normalizeEmail(email);
    _checkNew(newPassword);
    final cred = await _store.read(address);
    if (cred == null) throw const AuthException('Account not found.');
    final ok = _sameBytes(
      base64Decode(cred.hash),
      _hash(current, base64Decode(cred.salt), cred.iterations),
    );
    if (!ok) throw const AuthException('The current password is wrong.');
    await _store.write(address, _withPassword(cred, newPassword));
  }

  void _checkNew(String password) {
    if (password.length < minPasswordLength) {
      throw const AuthException(
        'Use at least $minPasswordLength characters for the password.',
      );
    }
  }

  EmailCredential _withPassword(EmailCredential cred, String password) {
    final salt = Uint8List.fromList([
      for (var i = 0; i < 16; i++) _random.nextInt(256),
    ]);
    return EmailCredential(
      name: cred.name,
      salt: base64Encode(salt),
      hash: base64Encode(_hash(password, salt, iterations)),
      iterations: iterations,
    ); // reset fields cleared
  }

  /// PBKDF2-HMAC-SHA256, one 32-byte block.
  @visibleForTesting
  static Uint8List pbkdf2(String password, Uint8List salt, int iterations) =>
      _hash(password, salt, iterations);

  static Uint8List _hash(String password, Uint8List salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final t = List<int>.of(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    return Uint8List.fromList(t);
  }

  /// Constant time, so timing does not hint at how much matched.
  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
