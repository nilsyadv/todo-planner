import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/harmonize.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/undo_popup.dart';
import '../domain/money.dart';
import 'money_providers.dart';

String formatMoney(int cents) {
  final f = NumberFormat.simpleCurrency(
    decimalDigits: cents % 100 == 0 ? 0 : 2,
  );
  return f.format(cents / 100);
}

/// Money: what is left this month, a quick "add expense" form, monthly bills
/// to tick off, and income. Everything stays on the device.
class MoneyScreen extends ConsumerStatefulWidget {
  const MoneyScreen({super.key});

  @override
  ConsumerState<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends ConsumerState<MoneyScreen> {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  String _category = moneyCategories.first.id;
  DateTime? _day; // null = today

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _addExpense(DateTime today) async {
    final cents = parseAmountCents(_amount.text);
    if (cents == null) {
      await showNoticePopup(context, 'Enter an amount like 12.50');
      return;
    }
    final repo = ref.read(moneyRepositoryProvider);
    final id = await repo.addEntry(
      income: false,
      title: _title.text,
      amountCents: cents,
      day: moneyDayKey(_day ?? today),
      category: _category,
    );
    _amount.clear();
    _title.clear();
    if (!mounted) return;
    setState(() => _day = null);
    await showUndoPopup(
      context,
      message: 'Expense added',
      onUndo: () => repo.deleteEntry(id),
    );
  }

  Future<DateTime?> _pickDay(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(moneyMonthProvider);
    final today = ref.watch(todayProvider);
    final key = monthKey(month);
    final entries = ref.watch(moneyEntriesProvider).value ?? const [];
    final bills = ref.watch(billsProvider).value ?? const [];
    final payments = ref.watch(billPaymentsProvider).value ?? const [];
    final summary = computeMonthSummary(
      month: key,
      entries: entries,
      bills: bills,
      payments: payments,
    );
    final monthEntries = [
      for (final e in entries)
        if (e.day.startsWith(key)) e,
    ];

    final hero = _Hero(summary: summary);
    final insights = _InsightsCard(
      insights: computeInsights(
        month: month,
        today: today,
        entries: entries,
        bills: bills,
        payments: payments,
      ),
      summary: summary,
    );
    final form = _AddExpenseCard(
      amount: _amount,
      title: _title,
      category: _category,
      day: _day ?? today,
      onCategory: (id) => setState(() => _category = id),
      onPickDay: () async {
        final d = await _pickDay(_day ?? today);
        if (d != null) setState(() => _day = DateTime(d.year, d.month, d.day));
      },
      onAdd: () => _addExpense(today),
    );
    final billsCard = _BillsCard(
      month: month,
      bills: bills,
      payments: payments,
      summary: summary,
    );
    final income = _EntriesCard(
      title: 'Income',
      icon: Icons.south_west,
      entries: [
        for (final e in monthEntries)
          if (e.isIncome) e,
      ],
      emptyText: 'No income this month yet.',
      addLabel: 'Add income',
      onAdd: () => _showIncomeDialog(context, ref, month, today),
    );
    final spending = _EntriesCard(
      title: 'Where it went',
      icon: Icons.north_east,
      entries: [
        for (final e in monthEntries)
          if (!e.isIncome) e,
      ],
      emptyText: 'No expenses this month yet.',
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Money')),
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 900;
          const gap = 12.0;
          Widget col(List<Widget> items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                items[i],
              ],
            ],
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
            children: [
              _MonthBar(month: month),
              const SizedBox(height: 8),
              hero,
              const SizedBox(height: gap),
              insights,
              const SizedBox(height: gap),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: col([form, spending])),
                    const SizedBox(width: gap),
                    Expanded(child: col([billsCard, income])),
                  ],
                )
              else
                col([form, billsCard, income, spending]),
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      GlassCard(radius: 28, padding: const EdgeInsets.all(16), child: child);
}

class _MonthBar extends ConsumerWidget {
  const _MonthBar({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(moneyMonthProvider.notifier);
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => notifier.shift(-1),
        ),
        Expanded(
          child: Text(
            DateFormat.yMMMM().format(month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => notifier.shift(1),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final segments = <Widget>[
      for (final e in summary.byCategory)
        Expanded(
          flex: e.value,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 1),
            color: harmonize(
              Color(moneyCategoryOf(e.key).color),
              Theme.of(context).colorScheme,
            ),
          ),
        ),
      if (summary.leftCents > 0)
        Expanded(
          flex: summary.leftCents,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 1),
            color: scheme.onSurface.withValues(alpha: 0.10),
          ),
        ),
    ];
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Left this month',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              summary.overspent
                  ? '-${formatMoney(-summary.leftCents)}'
                  : formatMoney(summary.leftCents),
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: summary.overspent ? scheme.error : null,
              ),
            ),
          ),
          Text(
            'Income ${formatMoney(summary.incomeCents)} · '
            'spent ${formatMoney(summary.spentCents)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: segments.isEmpty
                  ? ColoredBox(color: scheme.onSurface.withValues(alpha: 0.10))
                  : Row(children: segments),
            ),
          ),
          if (summary.byCategory.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final e in summary.byCategory)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: harmonize(
                            Color(moneyCategoryOf(e.key).color),
                            Theme.of(context).colorScheme,
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${moneyCategoryOf(e.key).label} ${formatMoney(e.value)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AddExpenseCard extends StatelessWidget {
  const _AddExpenseCard({
    required this.amount,
    required this.title,
    required this.category,
    required this.day,
    required this.onCategory,
    required this.onPickDay,
    required this.onAdd,
  });

  final TextEditingController amount;
  final TextEditingController title;
  final String category;
  final DateTime day;
  final ValueChanged<String> onCategory;
  final VoidCallback onPickDay;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Spending', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 130,
                child: TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(
                width: 200,
                child: TextField(
                  controller: title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'What for (optional)',
                    isDense: true,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onPickDay,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(DateFormat.yMMMd().format(day)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in moneyCategories)
                ChoiceChip(
                  label: Text(c.label),
                  selected: category == c.id,
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: Color(c.color),
                  ),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => onCategory(c.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: onAdd, child: const Text('Add expense')),
        ],
      ),
    );
  }
}

class _BillsCard extends ConsumerWidget {
  const _BillsCard({
    required this.month,
    required this.bills,
    required this.payments,
    required this.summary,
  });

  final DateTime month;
  final List<Bill> bills;
  final List<BillPayment> payments;
  final MonthSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final key = monthKey(month);
    final paid = {
      for (final p in payments)
        if (p.month == key) p.billId,
    };
    final repo = ref.read(moneyRepositoryProvider);
    final today = ref.watch(todayProvider);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Monthly bills',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (bills.isNotEmpty)
                Flexible(
                  child: Text(
                    '${paid.length}/${bills.length} paid · '
                    '${formatMoney(summary.billsTotalCents)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Add a bill',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => showBillDialog(context, ref),
              ),
            ],
          ),
          if (bills.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Add rent, phone, subscriptions... and tick them off as you pay.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final b in bills)
            Builder(
              builder: (context) {
                final isPaid = paid.contains(b.id);
                final due = b.dueDate(month.year, month.month);
                final late = !isPaid && due.isBefore(today);
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showBillDialog(context, ref, bill: b),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Checkbox(
                          value: isPaid,
                          shape: const CircleBorder(),
                          onChanged: (v) => repo.setBillPaid(
                            b.id,
                            key,
                            v ?? false,
                            b.amountCents,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  decoration: isPaid
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              Text(
                                isPaid
                                    ? 'Paid'
                                    : 'Due ${DateFormat.MMMd().format(due)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: late
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 120),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatMoney(b.amountCents),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// A list of expenses or income of the month, each with a delete button.
class _EntriesCard extends ConsumerWidget {
  const _EntriesCard({
    required this.title,
    required this.icon,
    required this.entries,
    required this.emptyText,
    this.addLabel,
    this.onAdd,
  });

  final String title;
  final IconData icon;
  final List<MoneyEntry> entries;
  final String emptyText;
  final String? addLabel;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final repo = ref.read(moneyRepositoryProvider);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              if (onAdd != null)
                IconButton(
                  tooltip: addLabel,
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onAdd,
                ),
            ],
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                emptyText,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color:
                          (e.isIncome
                                  ? scheme.primary
                                  : harmonize(
                                      Color(moneyCategoryOf(e.category).color),
                                      Theme.of(context).colorScheme,
                                    ))
                              .withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: e.isIncome
                          ? scheme.primary
                          : harmonize(
                              Color(moneyCategoryOf(e.category).color),
                              Theme.of(context).colorScheme,
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title.isEmpty
                              ? (e.isIncome
                                    ? 'Income'
                                    : moneyCategoryOf(e.category).label)
                              : e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          e.isIncome
                              ? DateFormat.MMMd().format(e.date)
                              : '${moneyCategoryOf(e.category).label} · '
                                    '${DateFormat.MMMd().format(e.date)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${e.isIncome ? '+' : '-'}${formatMoney(e.amountCents)}',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete ${e.title.isEmpty ? 'entry' : e.title}',
                    icon: const Icon(Icons.close, size: 18),
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      await repo.deleteEntry(e.id);
                      if (!context.mounted) return;
                      await showUndoPopup(
                        context,
                        message: e.isIncome
                            ? 'Income deleted'
                            : 'Expense deleted',
                        onUndo: () => repo.restoreEntry(e.id),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _showIncomeDialog(
  BuildContext context,
  WidgetRef ref,
  DateTime month,
  DateTime today,
) async {
  final title = TextEditingController();
  final amount = TextEditingController();
  var day = (today.year == month.year && today.month == month.month)
      ? today
      : DateTime(month.year, month.month, 1);
  String? error;
  final repo = ref.read(moneyRepositoryProvider);
  await showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        scrollable: true,
        title: const Text('Add income'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'From (optional)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount',
                errorText: error,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(DateFormat.yMMMd().format(day)),
              onPressed: () async {
                final d = await showDatePicker(
                  context: dialog,
                  initialDate: day,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => day = d);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final cents = parseAmountCents(amount.text);
              if (cents == null) {
                setState(() => error = 'Enter an amount like 1200');
                return;
              }
              await repo.addEntry(
                income: true,
                title: title.text,
                amountCents: cents,
                day: moneyDayKey(day),
              );
              if (dialog.mounted) Navigator.of(dialog).pop();
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}

/// Create a bill, or edit / delete [bill].
Future<void> showBillDialog(
  BuildContext context,
  WidgetRef ref, {
  Bill? bill,
}) async {
  final name = TextEditingController(text: bill?.name ?? '');
  final amount = TextEditingController(
    text: bill == null
        ? ''
        : (bill.amountCents / 100).toStringAsFixed(
            bill.amountCents % 100 == 0 ? 0 : 2,
          ),
  );
  var dueDay = bill?.dueDay ?? 1;
  var category = bill?.category ?? 'bills';
  String? nameError;
  String? amountError;
  final repo = ref.read(moneyRepositoryProvider);
  await showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        scrollable: true,
        title: Text(bill == null ? 'Add a bill' : 'Edit bill'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: nameError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount',
                errorText: amountError,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: dueDay,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Due on day'),
              items: [
                for (var d = 1; d <= 31; d++)
                  DropdownMenuItem(value: d, child: Text('$d of the month')),
              ],
              onChanged: (v) => setState(() => dueDay = v ?? dueDay),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in moneyCategories)
                  ChoiceChip(
                    label: Text(c.label),
                    selected: category == c.id,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => category = c.id),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          if (bill != null)
            TextButton(
              onPressed: () async {
                await repo.deleteBill(bill.id);
                if (!dialog.mounted) return;
                Navigator.of(dialog).pop();
                if (context.mounted) {
                  await showUndoPopup(
                    context,
                    message: 'Bill deleted',
                    onUndo: () => repo.restoreBill(bill.id),
                  );
                }
              },
              child: const Text('Delete'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final cents = parseAmountCents(amount.text);
              setState(() {
                nameError = name.text.trim().isEmpty ? 'Enter a name' : null;
                amountError = cents == null ? 'Enter an amount' : null;
              });
              if (nameError != null || cents == null) return;
              if (bill == null) {
                await repo.createBill(
                  name: name.text,
                  amountCents: cents,
                  dueDay: dueDay,
                  category: category,
                );
              } else {
                await repo.updateBill(
                  bill.id,
                  name: name.text,
                  amountCents: cents,
                  dueDay: dueDay,
                  category: category,
                );
              }
              if (dialog.mounted) Navigator.of(dialog).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

/// "Pace and context": small stat tiles under the hero.
class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.insights, required this.summary});

  final MoneyInsights insights;
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final i = insights;
    String pct(double v) => '${v.abs().round()}%';

    final tiles = <_Stat>[
      _Stat(
        icon: Icons.speed_outlined,
        label: 'Daily average',
        value: i.dailyAverageCents == null
            ? '–'
            : formatMoney(i.dailyAverageCents!),
        sub: i.daysCounted == 0
            ? 'Nothing counted yet'
            : 'over ${i.daysCounted} ${i.daysCounted == 1 ? 'day' : 'days'}',
      ),
      _Stat(
        icon: Icons.trending_up,
        label: i.projectedSpendCents == null ? 'Spent' : 'Month-end',
        value: formatMoney(i.projectedSpendCents ?? summary.spentCents),
        sub: i.projectedSpendCents == null
            ? 'in this month'
            : 'estimate at this pace',
      ),
      _Stat(
        icon: i.changePercent == null || i.changePercent! <= 0
            ? Icons.south_east
            : Icons.north_east,
        label: 'Against last month',
        value: i.changePercent == null
            ? '–'
            : '${i.changePercent! > 0 ? '+' : '-'}${pct(i.changePercent!)}',
        sub: i.previousSpentCents == 0
            ? 'No spending last month'
            : 'last month ${formatMoney(i.previousSpentCents)}',
        good: i.changePercent == null ? null : i.changePercent! <= 0,
      ),
      _Stat(
        icon: Icons.savings_outlined,
        label: 'Savings rate',
        value: i.savingsPercent == null
            ? '–'
            : '${i.savingsPercent! < 0 ? '-' : ''}${pct(i.savingsPercent!)}',
        sub: i.savingsPercent == null
            ? 'Add income to see it'
            : 'of your income kept',
        good: i.savingsPercent == null ? null : i.savingsPercent! >= 0,
      ),
      _Stat(
        icon: Icons.local_mall_outlined,
        label: 'Biggest expense',
        value: i.biggest == null ? '–' : formatMoney(i.biggest!.amountCents),
        sub: i.biggest == null
            ? 'No expenses yet'
            : (i.biggest!.title.isEmpty
                  ? moneyCategoryOf(i.biggest!.category).label
                  : i.biggest!.title),
      ),
      _Stat(
        icon: Icons.pie_chart_outline,
        label: 'Top category',
        value: i.topCategory == null
            ? '–'
            : moneyCategoryOf(i.topCategory).label,
        sub: i.topCategoryPercent == null
            ? 'No expenses yet'
            : '${pct(i.topCategoryPercent!)} of spending',
        dot: i.topCategory == null
            ? null
            : harmonize(
                Color(moneyCategoryOf(i.topCategory).color),
                Theme.of(context).colorScheme,
              ),
      ),
      _Stat(
        icon: Icons.event_note_outlined,
        label: 'Next bill',
        value: i.nextBill == null
            ? (i.unpaidBills == 0 ? 'All paid' : '–')
            : i.nextBill!.name,
        sub: i.nextBill == null
            ? 'Nothing left to pay'
            : '${DateFormat.MMMd().format(i.nextBillDue!)} · '
                  '${formatMoney(i.nextBill!.amountCents)}',
      ),
      _Stat(
        icon: i.overdueBills > 0
            ? Icons.warning_amber_rounded
            : Icons.check_circle_outline,
        label: 'Bills to pay',
        value: '${i.unpaidBills}',
        sub: i.overdueBills > 0
            ? '${i.overdueBills} overdue'
            : (i.unpaidBills == 0 ? 'You are up to date' : 'none overdue'),
        good: i.overdueBills > 0 ? false : null,
      ),
    ];

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This month in context',
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              const gap = 10.0;
              final cols = box.maxWidth >= 560 ? 4 : 2;
              final w = (box.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [for (final t in tiles) SizedBox(width: w, child: t)],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    this.good,
    this.dot,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;

  /// true = green, false = red, null = neutral.
  final bool? good;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tone = good == null
        ? scheme.onSurface
        : good!
        ? (dark ? const Color(0xFF7FD6A0) : const Color(0xFF1F8F4E))
        : scheme.error;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: dark ? 0.06 : 0.045),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (dot != null) ...[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: tone,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
