import 'dart:io';

class SafetyCopy {
  const SafetyCopy({required this.name, required this.createdAt});

  final String name;
  final DateTime createdAt;
}

/// Local copies of the data as it was just before a restore replaced it, so
/// a wrong restore can be undone.
abstract interface class SafetyCopyStore {
  Future<SafetyCopy> save(String json);

  /// Newest first.
  Future<List<SafetyCopy>> list();

  Future<String> read(String name);
}

/// One file per copy in an app-private folder; only the newest [keep] stay.
class FileSafetyCopyStore implements SafetyCopyStore {
  FileSafetyCopyStore(
    this._directory, {
    this.keep = 3,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  /// Resolved lazily (path_provider is async).
  final Future<Directory> Function() _directory;
  final int keep;
  final DateTime Function() _now;

  static const _prefix = 'before-restore-';
  static const _suffix = '.json';

  Future<Directory> _dir() async {
    final dir = await _directory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<SafetyCopy> save(String json) async {
    final dir = await _dir();
    final now = _now();
    final name = '$_prefix${now.microsecondsSinceEpoch}$_suffix';
    await File('${dir.path}/$name').writeAsString(json, flush: true);

    final all = await list();
    for (final old in all.skip(keep)) {
      await File('${dir.path}/${old.name}').delete();
    }
    return SafetyCopy(name: name, createdAt: now);
  }

  @override
  Future<List<SafetyCopy>> list() async {
    final dir = await _dir();
    final copies = <SafetyCopy>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(_prefix) || !name.endsWith(_suffix)) continue;
      final micros = int.tryParse(
        name.substring(_prefix.length, name.length - _suffix.length),
      );
      if (micros == null) continue;
      copies.add(
        SafetyCopy(
          name: name,
          createdAt: DateTime.fromMicrosecondsSinceEpoch(micros),
        ),
      );
    }
    copies.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copies;
  }

  @override
  Future<String> read(String name) async {
    // Only names this store produced: no path tricks.
    if (!name.startsWith(_prefix) ||
        !name.endsWith(_suffix) ||
        name.contains('/')) {
      throw ArgumentError.value(name, 'name');
    }
    final dir = await _dir();
    return File('${dir.path}/$name').readAsString();
  }
}
