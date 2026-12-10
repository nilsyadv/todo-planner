import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/money.dart';

class DriftMoneyRepository implements MoneyRepository {
  DriftMoneyRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Stream<List<MoneyEntry>> watchEntries() {
    final q = _db.select(_db.moneyEntries)
      ..where((e) => e.deletedAt.isNull())
      ..orderBy([
        (e) => OrderingTerm.desc(e.day),
        (e) => OrderingTerm.desc(e.createdAt),
      ]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          MoneyEntry(
            id: r.id,
            isIncome: r.kind == 'income',
            title: r.title,
            amountCents: r.amountCents,
            day: r.day,
            category: r.category,
          ),
      ],
    );
  }

  @override
  Future<String> addEntry({
    required bool income,
    required String title,
    required int amountCents,
    required String day,
    String? category,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.moneyEntries)
        .insert(
          MoneyEntriesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            kind: income ? 'income' : 'expense',
            title: Value(title.trim()),
            amountCents: amountCents,
            category: Value(income ? null : category),
            day: day,
          ),
        );
    return id;
  }

  @override
  Future<void> deleteEntry(String id) async {
    final now = _now();
    await (_db.update(_db.moneyEntries)..where((e) => e.id.equals(id))).write(
      MoneyEntriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> restoreEntry(String id) async {
    await (_db.update(_db.moneyEntries)..where((e) => e.id.equals(id))).write(
      MoneyEntriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(_now()),
      ),
    );
  }

  @override
  Stream<List<Bill>> watchBills() {
    final q = _db.select(_db.bills)
      ..where((b) => b.deletedAt.isNull())
      ..orderBy([
        (b) => OrderingTerm.asc(b.dueDay),
        (b) => OrderingTerm.asc(b.name),
      ]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          Bill(
            id: r.id,
            name: r.name,
            amountCents: r.amountCents,
            dueDay: r.dueDay,
            category: r.category,
          ),
      ],
    );
  }

  @override
  Future<String> createBill({
    required String name,
    required int amountCents,
    required int dueDay,
    String? category,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.bills)
        .insert(
          BillsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            name: name.trim(),
            amountCents: amountCents,
            dueDay: Value(dueDay.clamp(1, 31)),
            category: Value(category),
          ),
        );
    return id;
  }

  @override
  Future<void> updateBill(
    String id, {
    required String name,
    required int amountCents,
    required int dueDay,
    String? category,
  }) async {
    await (_db.update(_db.bills)..where((b) => b.id.equals(id))).write(
      BillsCompanion(
        name: Value(name.trim()),
        amountCents: Value(amountCents),
        dueDay: Value(dueDay.clamp(1, 31)),
        category: Value(category),
        updatedAt: Value(_now()),
      ),
    );
  }

  @override
  Future<void> deleteBill(String id) async {
    final now = _now();
    await (_db.update(_db.bills)..where((b) => b.id.equals(id))).write(
      BillsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> restoreBill(String id) async {
    await (_db.update(_db.bills)..where((b) => b.id.equals(id))).write(
      BillsCompanion(deletedAt: const Value(null), updatedAt: Value(_now())),
    );
  }

  @override
  Stream<List<BillPayment>> watchPayments() {
    final q = _db.select(_db.billPayments)..where((p) => p.deletedAt.isNull());
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          BillPayment(
            billId: r.billId,
            month: r.month,
            amountCents: r.amountCents,
          ),
      ],
    );
  }

  @override
  Future<void> setBillPaid(
    String billId,
    String month,
    bool paid,
    int amountCents,
  ) async {
    final now = _now();
    Expression<bool> where($BillPaymentsTable p) =>
        p.billId.equals(billId) & p.month.equals(month);
    final existing = await (_db.select(_db.billPayments)..where(where)).get();
    if (paid) {
      if (existing.isEmpty) {
        await _db
            .into(_db.billPayments)
            .insert(
              BillPaymentsCompanion.insert(
                id: _uuid.v4(),
                createdAt: now,
                updatedAt: now,
                billId: billId,
                month: month,
                amountCents: amountCents,
              ),
            );
      } else {
        await (_db.update(_db.billPayments)..where(where)).write(
          BillPaymentsCompanion(
            deletedAt: const Value(null),
            amountCents: Value(amountCents),
            updatedAt: Value(now),
          ),
        );
      }
    } else {
      await (_db.update(_db.billPayments)..where(where)).write(
        BillPaymentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }
  }
}
