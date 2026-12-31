import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/money/domain/money.dart';

MoneyEntry e(
  String day,
  int cents, {
  bool income = false,
  String? cat,
  String t = 'x',
}) => MoneyEntry(
  id: '$day$cents$t',
  isIncome: income,
  title: t,
  amountCents: cents,
  day: day,
  category: income ? null : (cat ?? 'groceries'),
);

void main() {
  group('spendPerDay', () {
    MonthSummary sum({int income = 310000, int spent = 100000}) => MonthSummary(
      incomeCents: income,
      spentCents: spent,
      byCategory: const [],
      billsTotalCents: 0,
      billsPaidCents: 0,
    );
    int? per(MonthSummary s, {int bills = 0, DateTime? month}) => spendPerDay(
      month: month ?? DateTime(2026, 12),
      today: DateTime(2026, 12, 22),
      summary: s,
      unpaidBillsCents: bills,
    );

    test('what is left after unpaid bills, over the days left with today', () {
      expect(per(sum()), 21000, reason: '10 days');
      expect(per(sum(), bills: 10000), 20000);
    });

    test('negative when the bills need more than is left', () {
      expect(per(sum(), bills: 300000), isNegative);
    });

    test('nothing for another month or without income', () {
      expect(per(sum(), month: DateTime(2026, 11)), isNull);
      expect(per(sum(income: 0)), isNull);
    });
  });

  final today = DateTime(2026, 12, 10);
  final dec = DateTime(2026, 12, 1);

  test('pace, projection and savings', () {
    final i = computeInsights(
      month: dec,
      today: today,
      entries: [
        e('2026-12-02', 10000),
        e('2026-12-05', 5000, cat: 'fun', t: 'Cinema'),
        e('2026-11-20', 30000),
        e('2026-12-01', 100000, income: true),
      ],
      bills: const [],
      payments: const [],
    );
    expect(i.everydayAverageCents, 1500); // 15000 / 10 days
    expect(i.projectedSpendCents, 46500); // 1500 * 31
    expect(i.savingsPercent, closeTo(85, 0.001));
    expect(i.everydayByDay, hasLength(31));
    expect(i.everydayByDay[1], 10000);
    expect(i.everydayByDay[4], 5000);
  });

  test('rent counts once in the estimate, unpaid bills are added', () {
    const net = Bill(id: 'n', name: 'Internet', amountCents: 4900, dueDay: 28);
    final i = computeInsights(
      month: dec,
      today: today,
      entries: [
        e('2026-12-01', 120000, cat: 'rent'),
        e('2026-12-05', 10000),
        e('2026-12-20', 7000), // written down ahead: not part of the pace
      ],
      bills: const [net],
      payments: const [],
    );
    expect(i.everydayByDay.first, 0, reason: 'rent is not everyday spending');
    expect(i.everydayAverageCents, 1000);
    // rent + the planned 7000 + the bill + 1000 a day for 31 days
    expect(i.projectedSpendCents, 120000 + 7000 + 4900 + 31000);
  });

  test('a past month counts all its days and has no projection', () {
    final i = computeInsights(
      month: DateTime(2026, 11, 1),
      today: today,
      entries: [e('2026-11-20', 30000)],
      bills: const [],
      payments: const [],
    );
    expect(i.everydayAverageCents, 1000);
    expect(i.projectedSpendCents, isNull);
  });

  test('an empty month and a future month have nothing to say', () {
    final i = computeInsights(
      month: DateTime(2027, 2, 1),
      today: today,
      entries: const [],
      bills: const [],
      payments: const [],
    );
    expect(i.everydayAverageCents, isNull);
    expect(i.savingsPercent, isNull);
    expect(i.projectedSpendCents, isNull);
  });

  test('only bills without a payment are still to pay', () {
    const rent = Bill(id: 'r', name: 'Rent', amountCents: 80000, dueDay: 3);
    const net = Bill(id: 'n', name: 'Internet', amountCents: 3000, dueDay: 15);
    const gym = Bill(id: 'g', name: 'Gym', amountCents: 2000, dueDay: 28);
    final i = computeInsights(
      month: dec,
      today: today,
      entries: const [],
      bills: const [rent, net, gym],
      payments: const [
        BillPayment(billId: 'g', month: '2026-12', amountCents: 2000),
      ],
    );
    expect(i.unpaidBillsCents, 83000);
  });

  test('every bill paid: nothing kept back', () {
    const rent = Bill(id: 'r', name: 'Rent', amountCents: 80000, dueDay: 3);
    final i = computeInsights(
      month: dec,
      today: today,
      entries: const [],
      bills: const [rent],
      payments: const [
        BillPayment(billId: 'r', month: '2026-12', amountCents: 80000),
      ],
    );
    expect(i.unpaidBillsCents, 0);
  });
}
