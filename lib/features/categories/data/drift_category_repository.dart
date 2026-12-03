import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/category.dart';

class DriftCategoryRepository implements CategoryRepository {
  DriftCategoryRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Stream<List<Category>> watchCategories() {
    final query = _db.select(_db.categories)
      ..where((c) => c.deletedAt.isNull())
      ..orderBy([
        (c) => OrderingTerm.asc(c.sortOrder),
        (c) => OrderingTerm.asc(c.createdAt),
      ]);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          Category(
            id: r.id,
            name: r.name,
            colorValue: r.colorValue,
            sortOrder: r.sortOrder,
          ),
      ],
    );
  }

  @override
  Future<String> createCategory(String name, int colorValue) async {
    final id = _uuid.v4();
    final now = _now();
    final maxExpr = _db.categories.sortOrder.max();
    final row =
        await (_db.selectOnly(_db.categories)
              ..addColumns([maxExpr])
              ..where(_db.categories.deletedAt.isNull()))
            .getSingle();
    final next = (row.read(maxExpr) ?? -1) + 1;
    await _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            name: name.trim(),
            colorValue: colorValue,
            sortOrder: Value(next),
          ),
        );
    return id;
  }

  @override
  Future<void> updateCategory(String id, String name, int colorValue) {
    return (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name.trim()),
        colorValue: Value(colorValue),
        updatedAt: Value(_now()),
      ),
    );
  }

  @override
  Future<int> countTasks(String id) async {
    final count = _db.tasks.id.count();
    final row =
        await (_db.selectOnly(_db.tasks)
              ..addColumns([count])
              ..where(
                _db.tasks.categoryId.equals(id) & _db.tasks.deletedAt.isNull(),
              ))
            .getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<void> deleteCategory(String id) async {
    final now = _now();
    await _db.transaction(() async {
      // Checked inside the transaction: nothing can slip in between.
      final used = await countTasks(id);
      if (used > 0) throw CategoryInUseException(used);
      await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    });
  }
}
