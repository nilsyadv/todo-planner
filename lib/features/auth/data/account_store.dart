import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/account.dart';

/// Remembers who is signed in. Only name and email are kept (no tokens: the
/// app does not call any API as the user at sign-in time).
abstract interface class AccountStore {
  Future<Account?> load();
  Future<void> save(Account? account);
}

class PrefsAccountStore implements AccountStore {
  static const _key = 'auth.account';

  @override
  Future<Account?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      return raw == null ? null : Account.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Could not read the account: $e');
      return null;
    }
  }

  @override
  Future<void> save(Account? account) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (account == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, jsonEncode(account.toJson()));
      }
    } catch (e) {
      debugPrint('Could not save the account: $e');
    }
  }
}
