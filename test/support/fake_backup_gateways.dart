import 'dart:typed_data';

import 'package:planner/features/backup/data/backup_file_gateway.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';

class FakeBackupFileGateway implements BackupFileGateway {
  final List<({String name, String json})> saved = [];
  bool saveResult = true;
  String? pickResult;

  @override
  Future<bool> save(String fileName, String json) async {
    saved.add((name: fileName, json: json));
    return saveResult;
  }

  @override
  Future<String?> pick() async => pickResult;

  final List<({String name, Uint8List bytes, String mime})> savedBytes = [];

  @override
  Future<bool> saveBytes(
    String fileName,
    Uint8List bytes,
    String mimeType,
  ) async {
    savedBytes.add((name: fileName, bytes: bytes, mime: mimeType));
    return saveResult;
  }
}

class FakeDriveGateway implements DriveGateway {
  FakeDriveGateway({this.isConfigured = true, this.email});

  @override
  bool isConfigured;

  @override
  String get cloudName => 'Google Drive';

  @override
  String get setupDoc => 'docs/google-drive-setup.md';

  String? email;
  final Map<String, ({DriveBackup meta, String json})> files = {};
  var _n = 0;

  DriveException? signInError;
  DriveException? uploadError;
  DriveException? deleteError;
  final List<String> deleted = [];

  @override
  Future<String?> signedInEmail() async => email;

  @override
  Future<String> signIn() async {
    if (signInError != null) throw signInError!;
    return email = 'me@example.com';
  }

  @override
  Future<void> signOut() async => email = null;

  @override
  Future<DriveBackup> upload(String name, String json) async {
    if (uploadError != null) throw uploadError!;
    final n = _n++;
    final meta = DriveBackup(
      id: 'file-$n',
      name: name,
      // Strictly increasing so "newest" is unambiguous.
      modified: DateTime.utc(2026, 1, 1).add(Duration(minutes: n)),
      sizeBytes: json.length,
    );
    files[meta.id] = (meta: meta, json: json);
    return meta;
  }

  @override
  Future<List<DriveBackup>> list() async {
    final all = files.values.map((f) => f.meta).toList()
      ..sort((a, b) => b.modified.compareTo(a.modified));
    return all;
  }

  @override
  Future<String> download(String id) async {
    final f = files[id];
    if (f == null) throw const DriveException('File not found.');
    return f.json;
  }

  @override
  Future<void> delete(String id) async {
    if (deleteError != null) throw deleteError!;
    deleted.add(id);
    files.remove(id);
  }
}
