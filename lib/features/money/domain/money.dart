/// Money: expenses, income and monthly bills. Plain Dart, no database types.
/// Amounts are whole cents so sums are exact.
library;

class MoneyCategory {
  const MoneyCategory(this.id, this.label, this.color, {String? short})
    : short = short ?? label;

  final String id;
  final String label;

  /// For small places.
  final String short;
  final int color;
}

/// Where an expense went. Order = order of the chips.
const moneyCategories = <MoneyCategory>[
  MoneyCategory('groceries', 'Groceries', 0xFF43A047),
  MoneyCategory('rent', 'Rent', 0xFF1E88E5),
  MoneyCategory('gas', 'Gas', 0xFFFB8C00),
  MoneyCategory('bills', 'Bills & subscriptions', 0xFF7E57C2, short: 'Bills'),
  MoneyCategory('loans', 'Loans & credit cards', 0xFF00ACC1, short: 'Loans'),
  MoneyCategory('fun', 'Fun & entertainment', 0xFFEC407A, short: 'Fun'),
  MoneyCategory('clothes', 'Clothes', 0xFFEF5350),
  MoneyCategory('other', 'Other', 0xFF8D8D8D),
];

MoneyCategory moneyCategoryOf(String? id) => moneyCategories.firstWhere(
  (c) => c.id == id,
  orElse: () => moneyCategories.last,
);

class MoneyEntry {
  const MoneyEntry({
    required this.id,
    required this.isIncome,
    required this.title,
    required this.amountCents,
    required this.day,
    this.category,
  });

  final String id;
  final bool isIncome;
  final String title;
  final int amountCents;

  /// Local day, yyyy-MM-dd.
  final String day;

  /// Null for income.
  final String? category;

  DateTime get date => DateTime.parse(day);
}

class Bill {
  const Bill({
    required this.id,
    required this.name,
    required this.amountCents,
    required this.dueDay,
    this.category,
  });

  final String id;
  final String name;
  final int amountCents;
  final int dueDay;
  final String? category;

  /// The due date in [year]-[month]; a short month uses its last day.
  DateTime dueDate(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, dueDay > last ? last : dueDay);
  }
}

class BillPayment {
  const BillPayment({
    required this.billId,
    required this.month,
    required this.amountCents,
  });

  final String billId;

  /// yyyy-MM
  final String month;
  final int amountCents;
}

/// `2026-12`: how a month is stored and compared.
String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// `2026-12-07`.
String moneyDayKey(DateTime d) =>
    '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

/// What one month looks like.
class MonthSummary {
  const MonthSummary({
    required this.incomeCents,
    required this.spentCents,
    required this.byCategory,
    required this.billsTotalCents,
    required this.billsPaidCents,
  });

  final int incomeCents;

  /// Expenses plus paid bills.
  final int spentCents;

  /// Spending per category id, biggest first.
  final List<MapEntry<String, int>> byCategory;

  /// All bills of the month / the part already paid.
  final int billsTotalCents;
  final int billsPaidCents;

  int get leftCents => incomeCents - spentCents;
  bool get overspent => leftCents < 0;
}

/// Pure: totals for [month] ("yyyy-MM"). Paid bills count as spending in their
/// own category (default "Bills & subscriptions"); unpaid bills do not, they
/// only show in [MonthSummary.billsTotalCents].
MonthSummary computeMonthSummary({
  required String month,
  required Iterable<MoneyEntry> entries,
  required Iterable<Bill> bills,
  required Iterable<BillPayment> payments,
}) {
  var income = 0;
  final byCat = <String, int>{};
  for (final e in entries) {
    if (!e.day.startsWith(month)) continue;
    if (e.isIncome) {
      income += e.amountCents;
    } else {
      final id = moneyCategoryOf(e.category).id;
      byCat[id] = (byCat[id] ?? 0) + e.amountCents;
    }
  }
  final billById = {for (final b in bills) b.id: b};
  var paid = 0;
  for (final p in payments) {
    if (p.month != month) continue;
    final bill = billById[p.billId];
    if (bill == null) continue; // a deleted bill
    paid += p.amountCents;
    final id = bill.category == null
        ? 'bills'
        : moneyCategoryOf(bill.category).id;
    byCat[id] = (byCat[id] ?? 0) + p.amountCents;
  }
  final spent = byCat.values.fold<int>(0, (a, b) => a + b);
  final sorted = byCat.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return MonthSummary(
    incomeCents: income,
    spentCents: spent,
    byCategory: sorted,
    billsTotalCents: bills.fold<int>(0, (a, b) => a + b.amountCents),
    billsPaidCents: paid,
  );
}

/// "12", "12.5", "1,234.50" -> cents; null when it is not a positive amount.
int? parseAmountCents(String input) {
  final text = input.trim().replaceAll(',', '').replaceAll(r'$', '');
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) return null;
  final whole = int.parse(match.group(1)!);
  final frac = (match.group(2) ?? '').padRight(2, '0');
  final cents = whole * 100 + int.parse(frac.isEmpty ? '0' : frac);
  return cents > 0 ? cents : null;
}

/// Pure: what can be spent each day until the end of the month, after the
/// bills still to pay. Negative when the bills need more than what is left.
/// Null for other months and when no income was entered.
int? spendPerDay({
  required DateTime month,
  required DateTime today,
  required MonthSummary summary,
  required int unpaidBillsCents,
}) {
  if (monthKey(month) != monthKey(today) || summary.incomeCents == 0) {
    return null;
  }
  final days = DateTime(today.year, today.month + 1, 0).day - today.day + 1;
  return ((summary.leftCents - unpaidBillsCents) / days).floor();
}

abstract class MoneyRepository {
  Stream<List<MoneyEntry>> watchEntries();
  Future<String> addEntry({
    required bool income,
    required String title,
    required int amountCents,
    required String day,
    String? category,
  });
  Future<void> deleteEntry(String id);
  Future<void> restoreEntry(String id);

  Stream<List<Bill>> watchBills();
  Future<String> createBill({
    required String name,
    required int amountCents,
    required int dueDay,
    String? category,
  });
  Future<void> updateBill(
    String id, {
    required String name,
    required int amountCents,
    required int dueDay,
    String? category,
  });
  Future<void> deleteBill(String id);
  Future<void> restoreBill(String id);

  Stream<List<BillPayment>> watchPayments();
  Future<void> setBillPaid(
    String billId,
    String month,
    bool paid,
    int amountCents,
  );
}

/// Paid about once a month: they say nothing about a normal day.
const _monthly = {'rent', 'bills', 'loans'};

/// What one month says beyond its totals.
class MoneyInsights {
  const MoneyInsights({
    required this.everydayByDay,
    required this.everydayAverageCents,
    required this.projectedSpendCents,
    required this.savingsPercent,
    required this.unpaidBillsCents,
  });

  /// Everyday spending (no rent, bills or loans) of each day of the month.
  final List<int> everydayByDay;

  /// Over the days so far; null in a month that has not started.
  final int? everydayAverageCents;

  /// Month-end estimate, current month only: what was spent once a month, the
  /// bills still to pay, and everyday spending going on as it did.
  final int? projectedSpendCents;

  /// Share of income still there (can be negative); null without income.
  final double? savingsPercent;

  final int unpaidBillsCents;
}

/// Pure: [month] is any day of the month shown, [today] the real today.
MoneyInsights computeInsights({
  required DateTime month,
  required DateTime today,
  required Iterable<MoneyEntry> entries,
  required Iterable<Bill> bills,
  required Iterable<BillPayment> payments,
}) {
  final key = monthKey(month);
  final summary = computeMonthSummary(
    month: key,
    entries: entries,
    bills: bills,
    payments: payments,
  );
  final days = List.filled(DateTime(month.year, month.month + 1, 0).day, 0);
  for (final e in entries) {
    if (e.isIncome || !e.day.startsWith(key)) continue;
    if (_monthly.contains(moneyCategoryOf(e.category).id)) continue;
    days[e.date.day - 1] += e.amountCents;
  }
  final cmp = (month.year * 12 + month.month) - (today.year * 12 + today.month);
  final counted = cmp < 0 ? days.length : (cmp == 0 ? today.day : 0);
  final everyday = days.take(counted).fold<int>(0, (a, b) => a + b);

  final paid = {
    for (final p in payments)
      if (p.month == key) p.billId,
  };
  final unpaid = bills
      .where((b) => !paid.contains(b.id))
      .fold<int>(0, (a, b) => a + b.amountCents);

  return MoneyInsights(
    everydayByDay: days,
    everydayAverageCents: counted == 0 ? null : (everyday / counted).round(),
    projectedSpendCents: cmp != 0
        ? null
        : summary.spentCents -
              everyday +
              unpaid +
              (everyday / counted * days.length).round(),
    savingsPercent: summary.incomeCents == 0
        ? null
        : summary.leftCents / summary.incomeCents * 100,
    unpaidBillsCents: unpaid,
  );
}
