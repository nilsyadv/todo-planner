import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Lets the person pick their own image or song. The file is copied into the
/// app's private folder, so it keeps working if the original moves. A seam:
/// tests use a fake.
abstract interface class UserMediaGateway {
  /// Returns the saved path, or null when cancelled or it failed.
  Future<String?> pickImage(String name);
  Future<String?> pickAudio(String name);

  /// Saves bytes (e.g. a profile photo fetched from an account).
  Future<String?> saveBytes(String name, List<int> bytes, {String? ext});

  Future<void> delete(String? path);
}

class FileUserMediaGateway implements UserMediaGateway {
  Future<String?> _pick(String name, FileType type, String title) async {
    try {
      final picked = await FilePicker.pickFile(dialogTitle: title, type: type);
      if (picked == null) return null;
      return await saveBytes(
        name,
        await picked.readAsBytes(),
        ext: picked.extension,
      );
    } catch (e) {
      debugPrint('Could not pick a file: $e');
      return null;
    }
  }

  @override
  Future<String?> pickImage(String name) =>
      _pick(name, FileType.image, 'Choose a picture');

  @override
  Future<String?> pickAudio(String name) =>
      _pick(name, FileType.audio, 'Choose a song');

  @override
  Future<String?> saveBytes(String name, List<int> bytes, {String? ext}) async {
    try {
      final dir = Directory(
        '${(await getApplicationSupportDirectory()).path}/media',
      );
      await dir.create(recursive: true);
      // A new name each time: image caches never show the old picture.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/$name-$stamp.${ext ?? 'jpg'}');
      await file.writeAsBytes(bytes, flush: true);
      // Drop older files of the same kind.
      await for (final f in dir.list()) {
        if (f is File &&
            f.path != file.path &&
            f.uri.pathSegments.last.startsWith('$name-')) {
          await f.delete();
        }
      }
      return file.path;
    } catch (e) {
      debugPrint('Could not save the file: $e');
      return null;
    }
  }

  @override
  Future<void> delete(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
