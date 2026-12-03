/// Where the account comes from. Only social sign-in exists: there are no
/// passwords in this app. `local` is a debug-build shortcut.
enum AuthProvider { google, microsoft, email, local }

class Account {
  const Account({
    required this.provider,
    required this.email,
    required this.name,
    this.photoUrl,
    this.photoPath,
    this.birthday,
    this.gender,
    this.needsPasswordReset = false,
  });

  final AuthProvider provider;
  final String email;

  /// Display name; may be empty.
  final String name;

  /// Profile picture address (Google). Null when the provider has none.
  final String? photoUrl;

  /// A picture saved on this device (picked by the person, or fetched from
  /// the account). Wins over [photoUrl].
  final String? photoPath;

  /// Date of birth when the provider shares it (date only). Can be entered
  /// by the user in the profile.
  final DateTime? birthday;

  /// "Male", "Female" or free text; null when unknown.
  final String? gender;

  /// Logged in with an emailed temporary password: must choose a new one.
  final bool needsPasswordReset;

  Account copyWith({
    String? name,
    String? photoUrl,
    String? photoPath,
    bool clearPhoto = false,
    DateTime? birthday,
    bool clearBirthday = false,
    String? gender,
    bool clearGender = false,
    bool? needsPasswordReset,
  }) => Account(
    provider: provider,
    email: email,
    name: name ?? this.name,
    photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
    photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
    birthday: clearBirthday ? null : (birthday ?? this.birthday),
    gender: clearGender ? null : (gender ?? this.gender),
    needsPasswordReset: needsPasswordReset ?? this.needsPasswordReset,
  );

  /// Fills what this account lacks from [other] (a fresher fetch).
  Account mergedWith(Account other) => Account(
    provider: provider,
    email: email.isEmpty ? other.email : email,
    name: name.isEmpty ? other.name : name,
    photoUrl: photoUrl ?? other.photoUrl,
    photoPath: photoPath ?? other.photoPath,
    birthday: birthday ?? other.birthday,
    gender: gender ?? other.gender,
    needsPasswordReset: needsPasswordReset,
  );

  /// Stable id of this user's private data on the device: the guest has one
  /// shared key, everyone else is told apart by provider and email.
  String get tenantKey {
    if (provider == AuthProvider.local) return 'guest';
    // FNV-1a, 64 bit: short and file-name safe (not a security hash).
    var h = 0xcbf29ce484222325;
    for (final unit
        in '${provider.name}:${(email.isEmpty ? name : email).toLowerCase()}'
            .codeUnits) {
      h = ((h ^ unit) * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return BigInt.from(h).toUnsigned(64).toRadixString(16).padLeft(16, '0');
  }

  /// A readable name from an email: "sam.lee@x.com" -> "Sam Lee".
  static String nameFromEmail(String email) {
    final local = email.split('@').first;
    final parts = local
        .split(RegExp(r'[._\-+0-9]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1));
    return parts.join(' ');
  }

  /// "Olivia" from "Olivia Mitchell": used in the greeting.
  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isNotEmpty && parts.first.isNotEmpty) return parts.first;
    final local = email.split('@').first;
    return local.isEmpty ? 'there' : local;
  }

  Map<String, String> toJson() => {
    'provider': provider.name,
    'email': email,
    'name': name,
    'photoUrl': ?photoUrl,
    'photoPath': ?photoPath,
    if (birthday != null)
      'birthday':
          '${birthday!.year.toString().padLeft(4, '0')}-'
          '${birthday!.month.toString().padLeft(2, '0')}-'
          '${birthday!.day.toString().padLeft(2, '0')}',
    'gender': ?gender,
    if (needsPasswordReset) 'needsPasswordReset': 'true',
  };

  static Account? fromJson(Object? json) {
    if (json is! Map) return null;
    final p = AuthProvider.values.where((v) => v.name == json['provider']);
    if (p.isEmpty) return null;
    return Account(
      provider: p.first,
      email: '${json['email'] ?? ''}',
      name: '${json['name'] ?? ''}',
      photoUrl: json['photoUrl'] as String?,
      photoPath: json['photoPath'] as String?,
      birthday: DateTime.tryParse('${json['birthday']}'),
      gender: json['gender'] as String?,
      needsPasswordReset: json['needsPasswordReset'] == 'true',
    );
  }
}

/// A message that is safe to show on the login screen.
class AuthException implements Exception {
  const AuthException(this.message, {this.code});

  final String message;

  /// Machine-readable reason, e.g. [noAccount], so the screen can offer the
  /// next step.
  final String? code;

  static const noAccount = 'no-account';

  @override
  String toString() => message;
}
