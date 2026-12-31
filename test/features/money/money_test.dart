import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/popup.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/money/data/drift_money_repository.dart';
import 'package:planner/features/money/domain/money.dart';

import '../../support/drawer_nav.dart';
import '../../support/memory_safety_store.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  MoneyEntry entry(
    String day,
    int cents, {
    bool income = false,
    String? category,
  }) => MoneyEntry(
    id: '$day$cents',
    isIncome: income,
    title: '',
    amountCents: cents,
    day: day,
    category: category,
  );

  /// The top pill row scrolls sideways: bring Money into view, then tap it.
  Future<void> openMoney(WidgetTester tester) async {
    await openFromDrawer(tester, 'Money');
  }

  Finder inDialog(String label) => find.descendant(
    of: find.byType(Popup),
    matching: find.widgetWithText(TextField, label),
  );

  group('amounts', () {
    test('parse to cents', () {
      expect(parseAmountCents('12'), 1200);
      expect(parseAmountCents('12.5'), 1250);
      expect(parseAmountCents('12.05'), 1205);
      expect(parseAmountCents(' 1,234.50 '), 123450);
      expect(parseAmountCents(r'$7'), 700);
    });

    test('reject what is not a positive amount', () {
      for (final bad in ['', 'abc', '0', '0.00', '-5', '1.234', '1e5', '.5']) {
        expect(parseAmountCents(bad), isNull, reason: bad);
      }
    });
  });

  group('month summary', () {
    const rent = Bill(
      id: 'rent',
      name: 'Rent',
      amountCents: 168500,
      dueDay: 1,
      category: 'rent',
    );
    const phone = Bill(
      id: 'phone',
      name: 'Phone',
      amountCents: 4000,
      dueDay: 15,
    );

    test('left = income minus expenses minus paid bills', () {
      final s = computeMonthSummary(
        month: '2026-12',
        entries: [
          entry('2026-12-01', 670000, income: true),
          entry('2026-12-03', 15000, category: 'groceries'),
          entry('2026-12-09', 5000, category: 'groceries'),
          entry('2026-11-30', 99999, category: 'fun'), // other month
        ],
        bills: [rent, phone],
        payments: const [
          BillPayment(billId: 'rent', month: '2026-12', amountCents: 168500),
          BillPayment(billId: 'phone', month: '2026-11', amountCents: 4000),
        ],
      );
      expect(s.incomeCents, 670000);
      expect(s.spentCents, 20000 + 168500);
      expect(s.leftCents, 670000 - 188500);
      expect(s.billsTotalCents, 172500);
      expect(s.billsPaidCents, 168500);
      // Biggest category first; the rent bill counts as Rent.
      expect(s.byCategory.map((e) => e.key), ['rent', 'groceries']);
      expect(s.overspent, isFalse);
    });

    test('unpaid bills and deleted bills do not count as spending', () {
      final s = computeMonthSummary(
        month: '2026-12',
        entries: [entry('2026-12-01', 1000, income: true)],
        bills: [phone],
        payments: const [
          BillPayment(billId: 'gone', month: '2026-12', amountCents: 500),
        ],
      );
      expect(s.spentCents, 0);
      expect(s.leftCents, 1000);
    });

    test('overspending is negative and flagged', () {
      final s = computeMonthSummary(
        month: '2026-12',
        entries: [entry('2026-12-02', 500, category: 'fun')],
        bills: const [],
        payments: const [],
      );
      expect(s.leftCents, -500);
      expect(s.overspent, isTrue);
    });

    test('a bill due on the 31st falls on the last day of a short month', () {
      const b = Bill(id: 'b', name: 'B', amountCents: 1, dueDay: 31);
      expect(b.dueDate(2026, 2), DateTime(2026, 2, 28));
      expect(b.dueDate(2028, 2), DateTime(2028, 2, 29));
      expect(b.dueDate(2026, 12), DateTime(2026, 12, 31));
    });
  });

  group('repository', () {
    late AppDatabase db;
    late DriftMoneyRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftMoneyRepository(db);
    });
    tearDown(() => db.close());

    test(
      'entries: newest day first, delete is soft and can be undone',
      () async {
        final a = await repo.addEntry(
          income: false,
          title: ' Milk ',
          amountCents: 350,
          day: '2026-12-02',
          category: 'groceries',
        );
        await repo.addEntry(
          income: true,
          title: 'Pay',
          amountCents: 100000,
          day: '2026-12-05',
          category: 'groceries', // ignored for income
        );
        final list = await repo.watchEntries().first;
        expect(list.map((e) => e.day), ['2026-12-05', '2026-12-02']);
        expect(list.first.category, isNull);
        expect(list.last.title, 'Milk');

        await repo.deleteEntry(a);
        expect(await repo.watchEntries().first, hasLength(1));
        await repo.restoreEntry(a);
        expect(await repo.watchEntries().first, hasLength(2));
      },
    );

    test('bills: create, edit, delete, restore', () async {
      final id = await repo.createBill(
        name: 'Rent',
        amountCents: 1000,
        dueDay: 40, // clamped
        category: 'rent',
      );
      var bills = await repo.watchBills().first;
      expect(bills.single.dueDay, 31);
      await repo.updateBill(
        id,
        name: 'Flat',
        amountCents: 2000,
        dueDay: 3,
        category: 'rent',
      );
      bills = await repo.watchBills().first;
      expect((bills.single.name, bills.single.amountCents), ('Flat', 2000));
      await repo.deleteBill(id);
      expect(await repo.watchBills().first, isEmpty);
      await repo.restoreBill(id);
      expect(await repo.watchBills().first, hasLength(1));
    });

    test('paying a bill is per month and can be undone', () async {
      final id = await repo.createBill(
        name: 'Phone',
        amountCents: 4000,
        dueDay: 1,
      );
      await repo.setBillPaid(id, '2026-12', true, 4000);
      await repo.setBillPaid(id, '2026-12', true, 4000); // no duplicate
      expect(await repo.watchPayments().first, hasLength(1));
      expect(await db.select(db.billPayments).get(), hasLength(1));
      await repo.setBillPaid(id, '2026-12', false, 4000);
      expect(await repo.watchPayments().first, isEmpty);
      await repo.setBillPaid(id, '2026-12', true, 4100);
      expect((await repo.watchPayments().first).single.amountCents, 4100);
      expect(await db.select(db.billPayments).get(), hasLength(1));
    });
  });

  group('backup', () {
    test('money survives a round trip', () async {
      final source = AppDatabase(NativeDatabase.memory());
      final target = AppDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      addTearDown(target.close);
      final repo = DriftMoneyRepository(source);
      await repo.addEntry(
        income: true,
        title: 'Pay',
        amountCents: 500,
        day: '2026-12-01',
      );
      final bill = await repo.createBill(
        name: 'Rent',
        amountCents: 900,
        dueDay: 1,
      );
      await repo.setBillPaid(bill, '2026-12', true, 900);

      final json = await BackupService(
        source,
        MemorySafetyCopyStore(),
      ).exportJson();
      expect(jsonDecode(json)['schemaVersion'], 9);
      final svc = BackupService(target, MemorySafetyCopyStore());
      await svc.restore(svc.parse(json));

      expect(await target.select(target.moneyEntries).get(), hasLength(1));
      expect(await target.select(target.bills).get(), hasLength(1));
      expect(await target.select(target.billPayments).get(), hasLength(1));
    });

    test('an old v3 backup (no money tables) still restores', () {
      final v3 = jsonEncode({
        'format': 'planner-backup',
        'schemaVersion': 3,
        'createdAt': '2026-06-01T10:00:00Z',
        'tables': {
          'categories': [],
          'tasks': [],
          'subtasks': [],
          'reminders': [],
          'recurrenceExceptions': [],
          'taskCompletions': [],
        },
      });
      final s = BackupSnapshot.parse(v3, supportedSchemaVersion: 4);
      expect(s.moneyEntries, isEmpty);
      expect(s.bills, isEmpty);
      expect(s.billPayments, isEmpty);
    });

    test('a payment for a missing bill is rejected', () {
      final bad = jsonEncode({
        'format': 'planner-backup',
        'schemaVersion': 4,
        'createdAt': '2026-06-01T10:00:00Z',
        'tables': {
          'categories': [],
          'tasks': [],
          'subtasks': [],
          'reminders': [],
          'recurrenceExceptions': [],
          'taskCompletions': [],
          'billPayments': [
            {
              'id': 'p',
              'createdAt': 1,
              'updatedAt': 1,
              'deletedAt': null,
              'billId': 'nope',
              'month': '2026-12',
              'amountCents': 5,
            },
          ],
        },
      });
      expect(
        () => BackupSnapshot.parse(bad, supportedSchemaVersion: 4),
        throwsA(isA<BackupException>()),
      );
    });
  });

  group('screen', () {
    testWidgets('open from the side bar', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Money');
      expect(find.text('Left this month'), findsOneWidget);
      expect(find.text('Add an expense'), findsOneWidget);
      expect(find.text('Bills to pay'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('add an expense: what is left goes down', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMoney(tester);

      await tester.enterText(find.byType(TextField).at(0), '12.50');
      await tester.ensureVisible(find.text('Note'));
      await tester.tap(find.text('Note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'Milk');
      await tester.ensureVisible(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Expense added'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('-\$12.50'), findsOneWidget); // left this month
      expect(find.text('Milk'), findsOneWidget);
      final rows = (await tester.runAsync(
        () => DriftMoneyRepository(app.db).watchEntries().first,
      ))!;
      expect(rows.single.amountCents, 1250);
      expect(rows.single.category, 'groceries');
      await app.shutDown(tester);
    });

    testWidgets('a wrong amount is refused and nothing is saved', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openMoney(tester);
      await tester.ensureVisible(find.text('Add'));
      await tester.tap(find.text('Add'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Enter an amount like 12.50'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => DriftMoneyRepository(app.db).watchEntries().first,
        ),
        isEmpty,
      );
      await app.shutDown(tester);
    });

    testWidgets('add a bill and tick it off', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMoney(tester);

      await tester.tap(find.byTooltip('Add a bill'));
      await tester.pumpAndSettle();
      await tester.enterText(inDialog('Name'), 'Rent');
      await tester.enterText(inDialog('Amount'), '1685');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Rent'), findsWidgets);

      await tester.ensureVisible(find.text('Mark paid'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark paid'));
      await tester.pumpAndSettle();
      expect(find.text('Mark paid'), findsNothing);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('-\$1,685'), findsOneWidget, reason: 'now spent');
      await app.shutDown(tester);
    });

    testWidgets('add income and delete it with undo', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMoney(tester);
      await tester.scrollUntilVisible(
        find.byTooltip('Add income'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.tap(find.byTooltip('Add income'));
      await tester.pumpAndSettle();
      await tester.enterText(inDialog('Amount'), '2000');
      await tester.tap(
        find.descendant(
          of: find.byType(Popup),
          matching: find.text('Add'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+\$2,000'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete entry'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Income deleted'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('+\$2,000'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('months can be browsed', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMoney(tester);
      final now = DateTime.now();
      final title = find.textContaining('${now.year}');
      expect(title, findsWidgets);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('Left this month'), findsOneWidget);
      await app.shutDown(tester);
    });
  });
}
