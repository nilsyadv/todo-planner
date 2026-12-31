import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// What a provider shared about the person. Every field can be missing.
class ProfileInfo {
  const ProfileInfo({this.name, this.photoUrl, this.birthday, this.gender});

  final String? name;
  final String? photoUrl;
  final DateTime? birthday;
  final String? gender;
}

/// Stands for "no year shared" in a birthday (a date always needs one).
const unknownBirthYear = 1900;

/// Read-only access to date of birth and gender. The basic profile is in the
/// list so one answer from Google holds every field.
const googleDetailScopes = [
  'https://www.googleapis.com/auth/userinfo.profile',
  'https://www.googleapis.com/auth/user.birthday.read',
  'https://www.googleapis.com/auth/user.gender.read',
];

/// Google People API (`people/me`): names, photos, birthdays, genders.
ProfileInfo parseGooglePerson(Map<String, dynamic> j) {
  Map<String, dynamic>? first(String key) {
    final list = j[key];
    if (list is! List || list.isEmpty) return null;
    // Prefer the entry from the Google account itself over contact data.
    final maps = [
      for (final e in list)
        if (e is Map<String, dynamic>) e,
    ];
    for (final m in maps) {
      final src = (m['metadata'] as Map?)?['source'] as Map?;
      if (src?['type'] == 'ACCOUNT') return m;
    }
    return maps.isEmpty ? null : maps.first;
  }

  DateTime? birthday;
  // The profile copy can lack the year: an entry with a year wins.
  bool hasYear(Object? e) {
    final date = e is Map ? e['date'] : null;
    final year = date is Map ? date['year'] : null;
    return year is int && year > 0;
  }

  final all = j['birthdays'];
  final dated = all is List ? all.where(hasYear).toList() : const [];
  final b = (dated.length == 1
      ? dated.first as Map
      : first('birthdays'))?['date'];
  if (b is Map && b['month'] is int && b['day'] is int) {
    // A birthday without a year is shared as year 0 / missing: keep the day.
    final year = b['year'] is int ? b['year'] as int : 0;
    birthday = DateTime(
      year == 0 ? unknownBirthYear : year,
      b['month'] as int,
      b['day'] as int,
    );
  }
  final gender = first('genders');
  final g = (gender?['formattedValue'] ?? gender?['value']) as String?;
  return ProfileInfo(
    name: first('names')?['displayName'] as String?,
    photoUrl: first('photos')?['url'] as String?,
    birthday: birthday,
    gender: g == null || g.isEmpty ? null : g[0].toUpperCase() + g.substring(1),
  );
}

/// Google's OpenID userinfo (`name`, `picture`, `given_name`...).
ProfileInfo parseGoogleUserInfo(Map<String, dynamic> j) {
  final name = (j['name'] as String?)?.trim();
  final picture = j['picture'] as String?;
  return ProfileInfo(
    name: name == null || name.isEmpty ? null : name,
    photoUrl: picture == null || picture.isEmpty ? null : picture,
  );
}

/// Microsoft Graph `/me`. Personal accounts usually share no birthday and
/// Graph has no gender field.
ProfileInfo parseGraphMe(Map<String, dynamic> j) {
  DateTime? birthday;
  final b = DateTime.tryParse('${j['birthday']}');
  if (b != null && b.year > 1900) birthday = DateTime(b.year, b.month, b.day);
  final name = j['displayName'] as String?;
  return ProfileInfo(
    name: name == null || name.isEmpty ? null : name,
    birthday: birthday,
  );
}

/// Everything Google shares about the person. [askMore] asks for birthday and
/// gender; when it is declined or fails, the basic profile is still used.
Future<ProfileInfo> fetchGoogleDetails(
  Map<String, String> basicHeaders, {
  required Future<Map<String, String>?> Function() askMore,
  http.Client? client,
}) async {
  Map<String, String>? more;
  try {
    more = await askMore();
  } catch (e) {
    debugPrint('Birthday and gender were not shared: $e');
  }
  return fetchGoogleProfile(more ?? basicHeaders, client: client);
}

/// Best effort: any failure means "nothing more known".
Future<ProfileInfo> fetchGoogleProfile(
  Map<String, String> authHeaders, {
  http.Client? client,
}) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(
      Uri.parse(
        'https://people.googleapis.com/v1/people/me'
        '?personFields=names,photos,birthdays,genders',
      ),
      headers: authHeaders,
    );
    if (r.statusCode != 200) {
      // 403 usually means the People API is off (docs/google-drive-setup.md).
      debugPrint('Google profile details: HTTP ${r.statusCode}');
      return const ProfileInfo();
    }
    return parseGooglePerson(jsonDecode(r.body) as Map<String, dynamic>);
  } catch (_) {
    return const ProfileInfo();
  } finally {
    if (client == null) c.close();
  }
}

Future<ProfileInfo> fetchGoogleUserInfo(
  Map<String, String> authHeaders, {
  http.Client? client,
}) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(
      Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
      headers: authHeaders,
    );
    if (r.statusCode != 200) return const ProfileInfo();
    return parseGoogleUserInfo(jsonDecode(r.body) as Map<String, dynamic>);
  } catch (_) {
    return const ProfileInfo();
  } finally {
    if (client == null) c.close();
  }
}

Future<ProfileInfo> fetchGraphProfile(
  String accessToken, {
  http.Client? client,
}) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(
      Uri.parse(
        'https://graph.microsoft.com/v1.0/me?\$select=displayName,birthday',
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (r.statusCode != 200) return const ProfileInfo();
    return parseGraphMe(jsonDecode(r.body) as Map<String, dynamic>);
  } catch (_) {
    return const ProfileInfo();
  } finally {
    if (client == null) c.close();
  }
}
