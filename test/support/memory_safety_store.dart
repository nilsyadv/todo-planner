import 'package:planner/features/backup/data/safety_copy_store.dart';

class MemorySafetyCopyStore implements SafetyCopyStore {
  final Map<String, String> files = {};
  final List<SafetyCopy> _list = [];
  var _n = 0;
  bool failOnSave = false;

  @override
  Future<SafetyCopy> save(String json) async {
    if (failOnSave) throw StateError('disk full');
    final copy = SafetyCopy(
      name: 'copy-${_n++}',
      createdAt: DateTime(2026, 1, 1).add(Duration(minutes: _n)),
    );
    files[copy.name] = json;
    _list.insert(0, copy);
    return copy;
  }

  @override
  Future<List<SafetyCopy>> list() async => List.of(_list);

  @override
  Future<String> read(String name) async => files[name]!;
}
