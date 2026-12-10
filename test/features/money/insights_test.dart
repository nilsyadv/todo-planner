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
  final today = DateTime(2026, 12, 10);
  final dec = DateTime(2026, 12, 1);

  test('pace, projection and change against last month', () {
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
    expect(i.daysCounted, 10);
    expect(i.dailyAverageCents, 1500); // 15000 / 10 days
    expect(i.projectedSpendCents, 46500); // 1500 * 31
    expect(i.previousSpentCents, 30000);
    expect(i.changePercent, closeTo(-50, 0.001));
    expect(i.savingsPercent, closeTo(85, 0.001));
    expect(i.biggest!.amountCents, 10000);
    expect(i.topCategory, 'groceries');
    expect(i.topCategoryPercent, closeTo(66.67, 0.01));
  });

  test('a past month counts all its days and has no projection', () {
    final i = computeInsights(
      month: DateTime(2026, 11, 1),
      today: today,
      entries: [e('2026-11-20', 30000)],
      bills: const [],
      payments: const [],
    );
    expect(i.daysCounted, 30);
    expect(i.dailyAverageCents, 1000);
    expect(i.projectedSpendCents, isNull);
    expect(i.changePercent, isNull, reason: 'no spending the month before');
  });

  test('an empty month and a future month have nothing to say', () {
    final i = computeInsights(
      month: DateTime(2027, 2, 1),
      today: today,
      entries: const [],
      bills: const [],
      payments: const [],
    );
    expect(i.dailyAverageCents, isNull);
    expect(i.savingsPercent, isNull);
    expect(i.biggest, isNull);
    expect(i.topCategory, isNull);
  });

  test('next bill, overdue and paid bills', () {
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
    expect(i.unpaidBills, 2);
    expect(i.overdueBills, 1, reason: 'rent was due on the 3rd');
    expect(i.nextBill!.name, 'Internet');
    expect(i.nextBillDue, DateTime(2026, 12, 15));
  });

  test('every bill paid: no next bill', () {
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
    expect(i.nextBill, isNull);
    expect(i.overdueBills, 0);
  });
}
