import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/widgets/date_time_popup.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../shell/presentation/top_nav.dart';
import '../../tasks/presentation/widgets/status_colors.dart';
import '../domain/money.dart';
import 'money_providers.dart';

String formatMoney(int cents) {
  final f = NumberFormat.simpleCurrency(
    decimalDigits: cents % 100 == 0 ? 0 : 2,
  );
  return f.format(cents / 100);
}

/// A daily amount without the cents, never rounded up.
String _perDay(int cents) =>
    formatMoney(cents >= 1000 ? cents ~/ 100 * 100 : cents);

/// Money: what can be spent a day, everyday spending by day, a quick "add an
/// expense" form, bills to pay, where the money went, and income. Everything
/// stays on the device.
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
  bool _note = false;

  /// Only the expenses of this category are listed; null = all.
  String? _filter;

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
    setState(() {
      _day = null;
      _note = false;
    });
    await showUndoPopup(
      context,
      message: 'Expense added',
      onUndo: () => repo.deleteEntry(id),
    );
  }

  Future<DateTime?> _pickDay(DateTime initial) => pickDate(
    context,
    initial: initial,
    first: DateTime(2000),
    last: DateTime(2100),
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

    final info = computeInsights(
      month: month,
      today: today,
      entries: entries,
      bills: bills,
      payments: payments,
    );
    final spending = [
      for (final e in monthEntries)
        if (!e.isIncome) e,
    ];
    // A category without spending (another month, all deleted) shows all.
    final filter = summary.byCategory.any((c) => c.key == _filter)
        ? _filter
        : null;
    final form = _AddExpenseCard(
      amount: _amount,
      title: _title,
      note: _note,
      category: _category,
      day: _day ?? today,
      isToday: _day == null || _day == today,
      onNote: () => setState(() => _note = !_note),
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
    );
    final income = _IncomeCard(
      entries: [
        for (final e in monthEntries)
          if (e.isIncome) e,
      ],
      summary: summary,
      savingsPercent: info.savingsPercent,
      onAdd: () => _showIncomeDialog(context, ref, month, today),
    );
    final where = _WhereCard(
      summary: summary,
      filter: filter,
      onFilter: (id) => setState(() => _filter = id == filter ? null : id),
    );
    final latest = _LatestCard(
      entries: [
        for (final e in spending)
          if (filter == null || moneyCategoryOf(e.category).id == filter) e,
      ],
      filter: filter,
      onClear: () => setState(() => _filter = null),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final width =
                box.maxWidth /
                MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
            const gap = 14.0;
            const space = SizedBox(width: gap, height: gap);
            final hero = _Hero(
              month: month,
              today: today,
              summary: summary,
              insights: info,
              perDay: spendPerDay(
                month: month,
                today: today,
                summary: summary,
                unpaidBillsCents: info.unpaidBillsCents,
              ),
              wide: width >= 700,
            );
            Widget col(List<Widget> items) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, w) in items.indexed) ...[if (i > 0) space, w],
              ],
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                MainPageHeader(
                  left: const PageTitle('Money'),
                  right: _MonthBar(month: month),
                ),
                space,
                if (width >= 1100)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              hero,
                              space,
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(child: where),
                                    space,
                                    Expanded(child: latest),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        space,
                        SizedBox(
                          width: 420,
                          child: col([form, billsCard, income]),
                        ),
                      ],
                    ),
                  )
                else if (width >= 700) ...[
                  hero,
                  space,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: col([form, billsCard, income])),
                      space,
                      Expanded(child: col([where, latest])),
                    ],
                  ),
                ] else
                  col([
                    hero,
                    form,
                    billsCard,
                    _Card(
                      child: _DailyBars(
                        month: month,
                        today: today,
                        insights: info,
                      ),
                    ),
                    where,
                    latest,
                    income,
                  ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => InnerCard(
    radius: 24,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
    child: child,
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w800),
  );
}

class _MonthBar extends ConsumerWidget {
  const _MonthBar({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(moneyMonthProvider.notifier);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => notifier.shift(-1),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 160 : 90),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              (wide ? DateFormat.yMMMM() : DateFormat.yMMM()).format(month),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => notifier.shift(1),
        ),
      ],
    );
  }
}

/// What can be spent a day, everyday spending so far, and how the income is
/// split.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.month,
    required this.today,
    required this.summary,
    required this.insights,
    required this.perDay,
    required this.wide,
  });

  final DateTime month, today;
  final MonthSummary summary;
  final MoneyInsights insights;
  final int? perDay;

  /// With the daily bars next to the amount.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final light = on.computeLuminance() > 0.5;
    final accent = light ? doneColor : on;
    final soft = on.withValues(alpha: 0.80);
    final income = summary.incomeCents;
    final spent = summary.spentCents;
    final toPay = insights.unpaidBillsCents;
    final name = DateFormat.MMMM().format(month);
    final thisMonth = month.year == today.year && month.month == today.month;
    final end = DateTime(month.year, month.month + 1, 0);
    final per = perDay != null && perDay! >= 0 ? perDay : null;
    final advice = per != null
        ? 'until ${DateFormat.MMMMd().format(end)}'
              '${toPay > 0 ? ', with ${formatMoney(toPay)} kept back for bills' : ''}'
        : perDay != null
        ? 'The bills still to pay need more than what is left.'
        : income == 0
        ? 'Add your income to see what you can spend a day.'
        : null;
    final free = income - spent - toPay;
    final parts = [
      (label: 'Spent', cents: spent, color: light ? upcomingColor : on),
      if (toPay > 0)
        (
          label: 'Bills',
          cents: toPay,
          color: light ? const Color(0xFFE8A33D) : on.withValues(alpha: 0.6),
        ),
      if (free > 0)
        (
          label: 'Free',
          cents: free,
          color: light ? doneColor : on.withValues(alpha: 0.3),
        ),
    ];
    final projected = insights.projectedSpendCents;
    final keep = projected == null || income == 0 ? null : income - projected;

    final amount = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          per != null
              ? 'You can spend each day'
              : thisMonth
              ? 'Left this month'
              : 'Left in $name',
          style: t.textTheme.titleSmall?.copyWith(
            color: accent,
            fontWeight: FontWeight.w700,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            per != null
                ? _perDay(per)
                : summary.overspent
                ? '-${formatMoney(-summary.leftCents)}'
                : formatMoney(summary.leftCents),
            style: t.textTheme.displayLarge?.copyWith(
              fontSize: wide ? 84 : 64,
              height: 1.15,
              letterSpacing: -2,
              fontWeight: FontWeight.w800,
              color: per == null && summary.overspent && light
                  ? const Color(0xFFFFB4A9)
                  : on,
            ),
          ),
        ),
        if (advice != null)
          Text(advice, style: t.textTheme.bodyLarge?.copyWith(color: soft)),
      ],
    );

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: EdgeInsets.all(wide ? 28 : 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: amount),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 5,
                    child: _DailyBars(
                      month: month,
                      today: today,
                      insights: insights,
                      ink: on,
                    ),
                  ),
                ],
              )
            else
              amount,
            if (income > 0 || spent > 0 || toPay > 0) ...[
              SizedBox(height: wide ? 26 : 18),
              ExcludeSemantics(
                child: SizedBox(
                  height: 16,
                  child: Row(
                    children: [
                      for (final (i, p) in parts.indexed) ...[
                        if (i > 0) const SizedBox(width: 3),
                        if (p.cents > 0)
                          Expanded(
                            flex: p.cents,
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 4),
                              decoration: BoxDecoration(
                                color: p.color,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 24,
                runSpacing: 6,
                children: [
                  for (final p in parts)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: p.color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${p.label} ${formatMoney(p.cents)}',
                            style: t.textTheme.bodyMedium?.copyWith(color: on),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (keep != null) ...[
              SizedBox(height: wide ? 26 : 16),
              Text.rich(
                TextSpan(
                  style: t.textTheme.bodyLarge?.copyWith(color: soft),
                  children: [
                    TextSpan(
                      text: keep >= 0
                          ? 'At this pace you keep about '
                          : 'At this pace you spend about ',
                    ),
                    TextSpan(
                      text: _perDay(keep.abs()),
                      style: TextStyle(color: on, fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: keep >= 0
                          ? ' of your ${formatMoney(income)} in $name.'
                          : ' more than your income in $name.',
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Spending of each day of the month without rent, bills and loans. Tap a bar
/// for its amount.
class _DailyBars extends StatelessWidget {
  const _DailyBars({
    required this.month,
    required this.today,
    required this.insights,
    this.ink,
  });

  final DateTime month, today;
  final MoneyInsights insights;

  /// Text colour on the dark card; null = on a white card.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final dark = ink != null;
    final text = ink ?? t.colorScheme.onSurface;
    final soft = dark
        ? text.withValues(alpha: 0.80)
        : t.colorScheme.onSurfaceVariant;
    final light = text.computeLuminance() > 0.5;
    final bar = dark && !light ? text.withValues(alpha: 0.6) : upcomingColor;
    final now = !dark
        ? t.colorScheme.primary
        : light
        ? doneColor
        : text;
    final days = insights.everydayByDay;
    final top = days.fold<int>(1, (a, b) => b > a ? b : a);
    final height = dark ? 176.0 : 120.0;
    final average = insights.everydayAverageCents;
    final isNow = month.year == today.year && month.month == today.month;
    final d = DateFormat.MMMd();
    final small = t.textTheme.bodySmall?.copyWith(color: text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: dark
                  ? Text(
                      'Everyday spending by day',
                      style: t.textTheme.titleSmall?.copyWith(color: text),
                    )
                  : const _Title('Everyday spending'),
            ),
            if (average != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_perDay(average)} a day',
                  textAlign: TextAlign.end,
                  style: t.textTheme.bodyMedium?.copyWith(color: soft),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, cents) in days.indexed)
                Expanded(
                  child: Tooltip(
                    message:
                        '${d.format(DateTime(month.year, month.month, i + 1))}, '
                        '${formatMoney(cents)}',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        constraints: const BoxConstraints(maxWidth: 12),
                        height: cents == 0
                            ? 3
                            : (height * cents / top).clamp(6, height),
                        decoration: BoxDecoration(
                          color: isNow && i + 1 == today.day
                              ? now
                              : cents == 0
                              ? text.withValues(alpha: 0.18)
                              : bar,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                d.format(DateTime(month.year, month.month)),
                style: small,
              ),
            ),
            if (isNow)
              Expanded(
                flex: 2,
                child: Text(
                  'Today, ${formatMoney(days[today.day - 1])}',
                  textAlign: TextAlign.center,
                  style: small,
                ),
              ),
            Expanded(
              child: Text(
                d.format(DateTime(month.year, month.month, days.length)),
                textAlign: TextAlign.end,
                style: small,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AddExpenseCard extends StatelessWidget {
  const _AddExpenseCard({
    required this.amount,
    required this.title,
    required this.note,
    required this.category,
    required this.day,
    required this.isToday,
    required this.onNote,
    required this.onCategory,
    required this.onPickDay,
    required this.onAdd,
  });

  final TextEditingController amount;
  final TextEditingController title;

  /// The note field is open.
  final bool note;
  final String category;
  final DateTime day;
  final bool isToday;
  final VoidCallback onNote;
  final ValueChanged<String> onCategory;
  final VoidCallback onPickDay;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final big = t.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final button = FilledButton.styleFrom(
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    Widget label(String text, [String? spoken]) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, semanticsLabel: spoken),
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TitleRow('Add an expense'),
          const SizedBox(height: 4),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: big,
            decoration: InputDecoration(
              hintText: '0.00',
              hintStyle: big?.copyWith(color: t.colorScheme.onSurfaceVariant),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 18, right: 10),
                child: Text(
                  NumberFormat.simpleCurrency().currencySymbol,
                  semanticsLabel: 'Amount',
                  style: big?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final c in moneyCategories)
                ChoiceChip(
                  label: Text(c.short),
                  // White chips would vanish on the white card.
                  color: category == c.id || t.brightness == Brightness.dark
                      ? null
                      : WidgetStatePropertyAll(
                          t.colorScheme.secondaryContainer,
                        ),
                  selected: category == c.id,
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: Color(c.color),
                  ),
                  showCheckmark: false,
                  onSelected: (_) => onCategory(c.id),
                ),
            ],
          ),
          if (note) ...[
            const SizedBox(height: 12),
            TextField(
              controller: title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What for'),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.tonal(
                  style: button,
                  onPressed: onPickDay,
                  child: label(
                    isToday ? 'Today' : DateFormat.MMMd().format(day),
                    'Date: ${isToday ? 'today' : DateFormat.yMMMd().format(day)}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: FilledButton.tonal(
                  style: button,
                  onPressed: onNote,
                  child: label('Note'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: FilledButton(
                  style: button,
                  onPressed: onAdd,
                  child: label('Add'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Title of a card with something on its right; equally high on every card.
class _TitleRow extends StatelessWidget {
  const _TitleRow(this.title, {this.right});

  final String title;
  final Widget? right;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        Expanded(child: _Title(title)),
        if (right != null) ...[const SizedBox(width: 8), right!],
      ],
    ),
  );
}

Widget _plus(String tooltip, VoidCallback onAdd) =>
    IconButton(tooltip: tooltip, icon: const Icon(Icons.add), onPressed: onAdd);

/// Name, a small line below, an amount that never overflows, and an action.
class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    this.dot,
    required this.title,
    required this.sub,
    this.subColor,
    required this.amount,
    this.amountColor,
    this.crossed = false,
    this.action,
  });

  final Color? dot, subColor, amountColor;
  final String title, sub, amount;
  final bool crossed;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (dot != null) ...[
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodyLarge?.copyWith(
                    decoration: crossed ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodySmall?.copyWith(
                    color: subColor ?? t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                amount,
                style: t.textTheme.bodyLarge?.copyWith(
                  color: amountColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 10), action!],
        ],
      ),
    );
  }
}

/// Bills of the month: late ones first, paid ones last. Tap a bill to edit it.
class _BillsCard extends ConsumerWidget {
  const _BillsCard({
    required this.month,
    required this.bills,
    required this.payments,
  });

  final DateTime month;
  final List<Bill> bills;
  final List<BillPayment> payments;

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
    DateTime dueOf(Bill b) => b.dueDate(month.year, month.month);
    final sorted = [...bills]
      ..sort((a, b) {
        final p = (paid.contains(a.id) ? 1 : 0) - (paid.contains(b.id) ? 1 : 0);
        return p != 0 ? p : dueOf(a).compareTo(dueOf(b));
      });
    String dueText(DateTime due) {
      final late = DateTime.utc(
        today.year,
        today.month,
        today.day,
      ).difference(DateTime.utc(due.year, due.month, due.day)).inDays;
      return late > 0
          ? '$late ${late == 1 ? 'day' : 'days'} late'
          : late == 0
          ? 'Due today'
          : 'Due ${DateFormat.MMMMd().format(due)}';
    }

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TitleRow(
            'Bills to pay',
            right: _plus('Add a bill', () => showBillDialog(context, ref)),
          ),
          if (bills.isEmpty)
            Text(
              'Add rent, phone, subscriptions... and mark them as you pay.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else if (paid.length >= bills.length)
            Text(
              'Every bill of this month is paid.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          for (final b in sorted)
            Builder(
              builder: (context) {
                final isPaid = paid.contains(b.id);
                final due = dueOf(b);
                final late = !isPaid && due.isBefore(today);
                void pay() => repo.setBillPaid(b.id, key, true, b.amountCents);
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showBillDialog(context, ref, bill: b),
                  child: _MoneyRow(
                    title: b.name,
                    sub: isPaid ? 'Paid' : dueText(due),
                    subColor: late ? scheme.error : null,
                    amount: formatMoney(b.amountCents),
                    crossed: isPaid,
                    action: isPaid
                        ? IconButton(
                            tooltip: 'Mark ${b.name} as not paid',
                            icon: const Icon(Icons.undo, size: 20),
                            onPressed: () => repo.setBillPaid(
                              b.id,
                              key,
                              false,
                              b.amountCents,
                            ),
                          )
                        : late
                        ? FilledButton(
                            onPressed: pay,
                            child: const Text('Mark paid'),
                          )
                        : FilledButton.tonal(
                            onPressed: pay,
                            child: const Text('Mark paid'),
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

/// A bar per category. Tap one to list only its expenses.
class _WhereCard extends StatelessWidget {
  const _WhereCard({
    required this.summary,
    required this.filter,
    required this.onFilter,
  });

  final MonthSummary summary;
  final String? filter;
  final ValueChanged<String> onFilter;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final soft = t.textTheme.bodyMedium?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final all = summary.byCategory;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TitleRow(
            'Where it went',
            right: all.isEmpty
                ? null
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatMoney(summary.spentCents), style: soft),
                    ),
                  ),
          ),
          if (all.isEmpty) Text('No expenses this month yet.', style: soft),
          for (final c in all)
            Semantics(
              button: true,
              selected: c.key == filter,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onFilter(c.key),
                child: Opacity(
                  opacity: filter == null || filter == c.key ? 1 : 0.45,
                  child: _CategoryBar(
                    category: moneyCategoryOf(c.key),
                    cents: c.value,
                    ratio: c.value / all.first.value,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _deleteButton(
  BuildContext context,
  MoneyRepository repo,
  MoneyEntry e,
) => IconButton(
  tooltip: 'Delete ${e.title.isEmpty ? 'entry' : e.title}',
  style: IconButton.styleFrom(backgroundColor: Colors.transparent),
  icon: Icon(
    Icons.close,
    size: 18,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  ),
  visualDensity: VisualDensity.compact,
  onPressed: () async {
    await repo.deleteEntry(e.id);
    if (!context.mounted) return;
    await showUndoPopup(
      context,
      message: e.isIncome ? 'Income deleted' : 'Expense deleted',
      onUndo: () => repo.restoreEntry(e.id),
    );
  },
);

/// The newest expenses, or those of one category.
class _LatestCard extends ConsumerStatefulWidget {
  const _LatestCard({
    required this.entries,
    required this.filter,
    required this.onClear,
  });

  final List<MoneyEntry> entries;
  final String? filter;
  final VoidCallback onClear;

  @override
  ConsumerState<_LatestCard> createState() => _LatestCardState();
}

class _LatestCardState extends ConsumerState<_LatestCard> {
  static const _short = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final _LatestCard(:entries, :filter, :onClear) = widget;
    final repo = ref.read(moneyRepositoryProvider);
    final all = _all || filter != null;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TitleRow(
            filter == null
                ? 'Latest expenses'
                : '${moneyCategoryOf(filter).short} this month',
            right: filter == null && entries.length <= _short
                ? null
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: TextButton(
                      onPressed: () {
                        setState(() => _all = !all);
                        if (filter != null) onClear();
                      },
                      child: Text(
                        all ? 'Show latest' : 'See all ${entries.length}',
                      ),
                    ),
                  ),
          ),
          if (entries.isEmpty)
            Text(
              filter == null
                  ? 'No expenses this month yet.'
                  : 'Only paid bills in this category.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          for (final e in all ? entries : entries.take(_short))
            _MoneyRow(
              dot: harmonize(
                Color(moneyCategoryOf(e.category).color),
                t.colorScheme,
              ),
              title: e.title.isEmpty
                  ? moneyCategoryOf(e.category).label
                  : e.title,
              sub:
                  '${DateFormat.MMMMd().format(e.date)}, '
                  '${moneyCategoryOf(e.category).short}',
              amount: formatMoney(e.amountCents),
              action: _deleteButton(context, repo, e),
            ),
        ],
      ),
    );
  }
}

/// Income of the month and how much of it is still there.
class _IncomeCard extends ConsumerWidget {
  const _IncomeCard({
    required this.entries,
    required this.summary,
    required this.savingsPercent,
    required this.onAdd,
  });

  final List<MoneyEntry> entries;
  final MonthSummary summary;
  final double? savingsPercent;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final repo = ref.read(moneyRepositoryProvider);
    final left = savingsPercent;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TitleRow('Income', right: _plus('Add income', onAdd)),
          if (entries.isEmpty)
            Text(
              'No income this month yet.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          for (final e in entries)
            _MoneyRow(
              title: e.title.isEmpty ? 'Income' : e.title,
              sub: DateFormat.MMMMd().format(e.date),
              amount: '+${formatMoney(e.amountCents)}',
              amountColor: t.brightness == Brightness.dark
                  ? const Color(0xFF7FD6A0)
                  : const Color(0xFF2B6A1E),
              action: _deleteButton(context, repo, e),
            ),
          if (left != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          left < 0
                              ? 'Spent more than came in'
                              : 'Still yours: ${left.round()}%',
                          style: t.textTheme.titleSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            formatMoney(summary.leftCents),
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: (left / 100).clamp(0, 1),
                      minHeight: 8,
                      color: scheme.primary,
                      backgroundColor: scheme.onPrimaryContainer.withValues(
                        alpha: 0.14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.category,
    required this.cents,
    required this.ratio,
  });

  final MoneyCategory category;
  final int cents;

  /// Against the biggest category.
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    formatMoney(cents),
                    style: t.textTheme.titleSmall,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              color: harmonize(Color(category.color), t.colorScheme),
              backgroundColor: t.colorScheme.onSurface.withValues(alpha: 0.07),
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
  await showPopup<void>(
    context,
    form: true,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => Popup(
        title: 'Add income',
        main: FilledButton(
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
        children: [
          TextField(
            controller: title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'From (optional)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Amount', errorText: error),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(DateFormat.yMMMd().format(day)),
            onPressed: () async {
              final d = await pickDate(
                dialog,
                initial: day,
                first: DateTime(2000),
                last: DateTime(2100),
              );
              if (d != null) setState(() => day = d);
            },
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
  await showPopup<void>(
    context,
    form: true,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => Popup(
        title: bill == null ? 'Add a bill' : 'Edit bill',
        side: bill == null
            ? null
            : PopupDeleteButton(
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
              ),
        main: FilledButton(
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
          const SizedBox(height: 10),
          PopupPair(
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
            DropdownButtonFormField<int>(
              initialValue: dueDay,
              isExpanded: true,
              borderRadius: BorderRadius.circular(18),
              decoration: const InputDecoration(labelText: 'Due on day'),
              items: [
                for (var d = 1; d <= 31; d++)
                  DropdownMenuItem(value: d, child: Text('$d')),
              ],
              onChanged: (v) => setState(() => dueDay = v ?? dueDay),
            ),
          ),
          const PopupLabel('Category'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in moneyCategories)
                ChoiceChip(
                  label: Text(c.label),
                  selected: category == c.id,
                  onSelected: (_) => setState(() => category = c.id),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
