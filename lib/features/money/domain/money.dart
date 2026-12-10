/// Money: expenses, income and monthly bills. Plain Dart, no database types.
/// Amounts are whole cents so sums are exact.
library;

class MoneyCategory {
  const MoneyCategory(this.id, this.label, this.color);

  final String id;
  final String label;
  final int color;
}

/// Where an expense went. Order = order of the chips.
const moneyCategories = <MoneyCategory>[
  MoneyCategory('groceries', 'Groceries', 0xFF43A047),
  MoneyCategory('rent', 'Rent', 0xFF1E88E5),
  MoneyCategory('gas', 'Gas', 0xFFFB8C00),
  MoneyCategory('bills', 'Bills & subscriptions', 0xFF7E57C2),
  MoneyCategory('loans', 'Loans & credit cards', 0xFF00ACC1),
  MoneyCategory('fun', 'Fun & entertainment', 0xFFEC407A),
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

/// Extra context for one month: pace, projection, change against the month
/// before, savings rate, biggest expense, top category and the next bill.
class MoneyInsights {
  const MoneyInsights({
    required this.daysCounted,
    required this.dailyAverageCents,
    required this.projectedSpendCents,
    required this.previousSpentCents,
    required this.changePercent,
    required this.savingsPercent,
    required this.biggest,
    required this.topCategory,
    required this.topCategoryPercent,
    required this.nextBill,
    required this.nextBillDue,
    required this.overdueBills,
    required this.unpaidBills,
  });

  /// Days the pace is counted over (today's date in the current month, the
  /// whole month in a past one, 0 in a future one).
  final int daysCounted;

  /// Null when nothing is counted yet.
  final int? dailyAverageCents;

  /// Month-end estimate at the current pace: current month only.
  final int? projectedSpendCents;

  final int previousSpentCents;

  /// Spending against last month, in percent; null when last month had none.
  final double? changePercent;

  /// Share of income kept (can be negative); null without income.
  final double? savingsPercent;

  final MoneyEntry? biggest;
  final String? topCategory;
  final double? topCategoryPercent;

  /// The next bill still to pay, and when it is due (null: none left).
  final Bill? nextBill;
  final DateTime? nextBillDue;
  final int overdueBills;
  final int unpaidBills;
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
  final prevKey = monthKey(DateTime(month.year, month.month - 1));
  final summary = computeMonthSummary(
    month: key,
    entries: entries,
    bills: bills,
    payments: payments,
  );
  final prev = computeMonthSummary(
    month: prevKey,
    entries: entries,
    bills: bills,
    payments: payments,
  );
  final inMonth = DateTime(month.year, month.month + 1, 0).day;
  final cmp = (month.year * 12 + month.month) - (today.year * 12 + today.month);
  final counted = cmp < 0 ? inMonth : (cmp == 0 ? today.day : 0);
  final daily = counted == 0 ? null : (summary.spentCents / counted).round();
  final projected = cmp == 0 && counted > 0
      ? (summary.spentCents / counted * inMonth).round()
      : null;

  MoneyEntry? biggest;
  for (final e in entries) {
    if (e.isIncome || !e.day.startsWith(key)) continue;
    if (biggest == null || e.amountCents > biggest.amountCents) biggest = e;
  }

  final paid = {
    for (final p in payments)
      if (p.month == key) p.billId,
  };
  final unpaid = [
    for (final b in bills)
      if (!paid.contains(b.id)) b,
  ]..sort((a, b) => a.dueDay.compareTo(b.dueDay));
  final dueOf = {
    for (final b in unpaid) b.id: b.dueDate(month.year, month.month),
  };
  final todayOnly = DateTime(today.year, today.month, today.day);
  final overdue = cmp > 0
      ? 0
      : unpaid.where((b) => dueOf[b.id]!.isBefore(todayOnly) || cmp < 0).length;
  Bill? next;
  for (final b in unpaid) {
    final due = dueOf[b.id]!;
    if (cmp < 0 || !due.isBefore(todayOnly)) {
      next = b;
      break;
    }
  }

  final top = summary.byCategory.isEmpty ? null : summary.byCategory.first;
  return MoneyInsights(
    daysCounted: counted,
    dailyAverageCents: daily,
    projectedSpendCents: projected,
    previousSpentCents: prev.spentCents,
    changePercent: prev.spentCents == 0
        ? null
        : (summary.spentCents - prev.spentCents) / prev.spentCents * 100,
    savingsPercent: summary.incomeCents == 0
        ? null
        : summary.leftCents / summary.incomeCents * 100,
    biggest: biggest,
    topCategory: top?.key,
    topCategoryPercent: top == null || summary.spentCents == 0
        ? null
        : top.value / summary.spentCents * 100,
    nextBill: next,
    nextBillDue: next == null ? null : dueOf[next.id],
    overdueBills: overdue,
    unpaidBills: unpaid.length,
  );
}
