import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../domain/attachment.dart';

class FileAttachmentFiles implements AttachmentFiles {
  static const _uuid = Uuid();

  Future<Directory> _dir() async {
    final dir = Directory(
      '${(await getApplicationSupportDirectory()).path}/attachments',
    );
    await dir.create(recursive: true);
    return dir;
  }

  /// Letters, digits, dot, dash, underscore only: safe on every file system.
  static String safeName(String name) {
    final s = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return s.isEmpty ? 'file' : s;
  }

  @override
  Future<PickedAttachment?> pick({required bool image}) async {
    final PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(
        dialogTitle: image ? 'Choose a photo' : 'Choose a file',
        type: image ? FileType.image : FileType.any,
      );
    } catch (e) {
      debugPrint('Could not pick an attachment: $e');
      throw const AttachmentException('Could not open the file picker.');
    }
    if (picked == null) return null;
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > maxAttachmentBytes) {
        throw AttachmentException(
          'That file is too big (${formatBytes(bytes.length)}). The limit is '
          '${formatBytes(maxAttachmentBytes)}.',
        );
      }
      final name = picked.name;
      final file = File(
        '${(await _dir()).path}/${_uuid.v4()}-${safeName(name)}',
      );
      await file.writeAsBytes(bytes, flush: true);
      return PickedAttachment(
        name: name,
        path: file.path,
        isImage: image,
        sizeBytes: bytes.length,
      );
    } on AttachmentException {
      rethrow;
    } catch (e) {
      debugPrint('Could not copy the attachment: $e');
      throw const AttachmentException('Could not read that file.');
    }
  }

  @override
  Future<void> delete(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('Could not delete the attachment file: $e');
    }
  }

  @override
  Future<bool> saveCopy(String path, String name) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: await File(path).readAsBytes(),
        dialogTitle: 'Save a copy',
      );
      return uri != null;
    } catch (e) {
      debugPrint('Could not save a copy: $e');
      return false;
    }
  }
}
