import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whose data is on screen. Every signed-in user (and the guest) is a tenant:
/// a private database file and a private set of settings on this device.
@immutable
class Tenant {
  const Tenant({required this.key, required this.dbName, required this.prefix});

  /// Stable id of the user (see `Account.tenantKey`).
  final String key;

  /// SQLite file name.
  final String dbName;

  /// Prepended to every SharedPreferences / secure-storage key of this user.
  /// Empty for the user who inherited the data from before multi-user.
  final String prefix;
}

/// Maps a tenant key to its database and settings namespace, and remembers
/// the choice. Synchronous on purpose: providers need it without awaiting.
abstract interface class TenantRegistry {
  Tenant resolve(String key);

  /// Whether this device already has data for [key] (so signing in is a
  /// return, not a first sign-up).
  bool isKnown(String key);

  /// Makes [key] use the data of [fromKey] (the same person signing in
  /// another way, for example Google after an email account). No-op when
  /// [fromKey] is unknown or [key] is already known.
  void adopt(String key, {required String fromKey});

  /// Remembers which tenant is on screen (for the home-screen widget's
  /// background engine, which has no providers). Null = nobody.
  void setActive(Tenant? tenant);
}

/// The file the app used before it had users: the first tenant to ask for a
/// database takes it over, so nobody loses their existing tasks.
const legacyDbName = 'planner';

class PrefsTenantRegistry implements TenantRegistry {
  PrefsTenantRegistry._(this._prefs)
    : _map = _readMap(_prefs),
      _legacyClaimed = _prefs.getBool(_claimedKey) ?? false;

  static const _mapKey = 'tenants.map';
  static const _claimedKey = 'tenants.legacyClaimed';
  static const _activeDb = 'tenants.activeDb';
  static const _activePrefix = 'tenants.activePrefix';

  final SharedPreferences _prefs;
  final Map<String, String> _map;
  bool _legacyClaimed;

  static Future<PrefsTenantRegistry> load() async =>
      PrefsTenantRegistry._(await SharedPreferences.getInstance());

  static Map<String, String> _readMap(SharedPreferences p) {
    try {
      final raw = p.getString(_mapKey);
      if (raw == null) return {};
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  @override
  bool isKnown(String key) => _map.containsKey(key);

  @override
  void adopt(String key, {required String fromKey}) {
    final from = _map[fromKey];
    if (from == null || _map.containsKey(key)) return;
    _map[key] = from;
    _prefs.setString(_mapKey, jsonEncode(_map));
  }

  @override
  Tenant resolve(String key) {
    var db = _map[key];
    if (db == null) {
      if (!_legacyClaimed) {
        db = legacyDbName;
        _legacyClaimed = true;
        _prefs.setBool(_claimedKey, true);
      } else {
        db = 'planner_$key';
      }
      _map[key] = db;
      _prefs.setString(_mapKey, jsonEncode(_map));
    }
    return Tenant(
      key: key,
      dbName: db,
      prefix: db == legacyDbName ? '' : 'u.$key.',
    );
  }

  @override
  void setActive(Tenant? tenant) {
    if (tenant == null) {
      _prefs.remove(_activeDb);
      _prefs.remove(_activePrefix);
    } else {
      _prefs.setString(_activeDb, tenant.dbName);
      _prefs.setString(_activePrefix, tenant.prefix);
    }
  }

  /// For the home-screen widget's background engine: who is signed in?
  static Future<({String dbName, String prefix})?> active() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    final db = p.getString(_activeDb);
    if (db == null) return null;
    return (dbName: db, prefix: p.getString(_activePrefix) ?? '');
  }
}

/// No persistence: tests and fallbacks.
class MemoryTenantRegistry implements TenantRegistry {
  final _map = <String, String>{};
  Tenant? active;

  @override
  bool isKnown(String key) => _map.containsKey(key);

  @override
  void adopt(String key, {required String fromKey}) {
    final from = _map[fromKey];
    if (from != null && !_map.containsKey(key)) _map[key] = from;
  }

  @override
  Tenant resolve(String key) {
    final db = _map.putIfAbsent(
      key,
      () => _map.isEmpty ? legacyDbName : 'planner_$key',
    );
    return Tenant(
      key: key,
      dbName: db,
      prefix: db == legacyDbName ? '' : 'u.$key.',
    );
  }

  @override
  void setActive(Tenant? tenant) => active = tenant;
}
