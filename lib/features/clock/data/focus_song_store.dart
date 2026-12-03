import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The song the person chose for a focus mode (null = the built-in track).
abstract interface class FocusSongStore {
  Future<String?> load(String mode);
  Future<void> save(String mode, String? path);
}

class PrefsFocusSongStore implements FocusSongStore {
  PrefsFocusSongStore({this.prefix = ''});

  final String prefix;

  String _key(String mode) => '${prefix}focus.song.$mode';

  @override
  Future<String?> load(String mode) async {
    try {
      return (await SharedPreferences.getInstance()).getString(_key(mode));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(String mode, String? path) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (path == null) {
        await p.remove(_key(mode));
      } else {
        await p.setString(_key(mode), path);
      }
    } catch (e) {
      debugPrint('Could not save the focus song: $e');
    }
  }
}
