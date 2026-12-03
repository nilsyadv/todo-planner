import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Saving and picking backup files through the system file dialogs. A seam so
/// tests need no platform channels.
abstract interface class BackupFileGateway {
  /// Asks the user where to save. False if they cancelled.
  Future<bool> save(String fileName, String json);

  /// Asks the user for a backup file. Null if they cancelled.
  Future<String?> pick();

  /// Saves any file (CSV, PDF) through the system dialog. False if cancelled.
  Future<bool> saveBytes(String fileName, Uint8List bytes, String mimeType);
}

class FilePickerBackupFileGateway implements BackupFileGateway {
  @override
  Future<bool> save(String fileName, String json) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(json)),
      mimeType: 'application/json',
      dialogTitle: 'Save backup',
    );
    return uri != null;
  }

  @override
  Future<bool> saveBytes(
    String fileName,
    Uint8List bytes,
    String mimeType,
  ) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: 'Save file',
    );
    return uri != null;
  }

  @override
  Future<String?> pick() async {
    // FileType.any: some Android pickers hide .json files that were saved
    // with a generic type. The content is validated anyway.
    final file = await FilePicker.pickFile(dialogTitle: 'Choose a backup');
    if (file == null) return null;
    return utf8.decode(await file.readAsBytes());
  }
}
