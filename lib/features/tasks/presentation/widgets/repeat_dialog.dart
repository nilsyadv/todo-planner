import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/recurrence.dart';

enum _End { never, onDate, afterCount }

/// Custom repeat: interval, unit, weekdays (weekly) and end condition.
class RepeatDialog extends StatefulWidget {
  const RepeatDialog({super.key, required this.initial, required this.start});

  final RepeatRule initial;

  /// First occurrence; the end date cannot be before it.
  final DateTime start;

  @override
  State<RepeatDialog> createState() => _RepeatDialogState();
}

class _RepeatDialogState extends State<RepeatDialog> {
  late RepeatFrequency _frequency = widget.initial.frequency;
  late final TextEditingController _interval = TextEditingController(
    text: '${widget.initial.interval}',
  );
  late final TextEditingController _count = TextEditingController(
    text: '${widget.initial.count ?? 10}',
  );
  late final Set<int> _weekdays = {...widget.initial.weekdays};
  late DateTime _until =
      widget.initial.untilDate ??
      DateTime(widget.start.year, widget.start.month + 1, widget.start.day);
  late _End _end = widget.initial.untilDate != null
      ? _End.onDate
      : widget.initial.count != null
      ? _End.afterCount
      : _End.never;

  @override
  void dispose() {
    _interval.dispose();
    _count.dispose();
    super.dispose();
  }

  int? get _intervalValue {
    final v = int.tryParse(_interval.text);
    return (v == null || v < 1 || v > 999) ? null : v;
  }

  int? get _countValue {
    final v = int.tryParse(_count.text);
    return (v == null || v < 1 || v > 999) ? null : v;
  }

  bool get _valid =>
      _intervalValue != null &&
      (_end != _End.afterCount || _countValue != null);

  RepeatRule _build() {
    return RepeatRule(
      frequency: _frequency,
      interval: _intervalValue!,
      weekdays: _frequency == RepeatFrequency.weekly ? _weekdays : const {},
      untilDate: _end == _End.onDate ? _until : null,
      count: _end == _End.afterCount ? _countValue : null,
    );
  }

  Future<void> _pickUntil() async {
    final first = DateTime(
      widget.start.year,
      widget.start.month,
      widget.start.day,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: _until.isBefore(first) ? first : _until,
      firstDate: first,
      lastDate: DateTime(first.year + 20),
    );
    if (picked != null) setState(() => _until = picked);
  }

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return AlertDialog(
      scrollable: true,
      title: const Text('Custom repeat'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wrap, not Row: with a large font the unit picker moves to its own
            // line instead of overflowing.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              children: [
                const Text('Every'),
                const SizedBox(width: 12),
                SizedBox(
                  width: 64,
                  child: TextField(
                    controller: _interval,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'N',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 150,
                  child: DropdownButton<RepeatFrequency>(
                    isExpanded: true,
                    value: _frequency,
                    items: const [
                      DropdownMenuItem(
                        value: RepeatFrequency.daily,
                        child: Text('days'),
                      ),
                      DropdownMenuItem(
                        value: RepeatFrequency.weekly,
                        child: Text('weeks'),
                      ),
                      DropdownMenuItem(
                        value: RepeatFrequency.monthly,
                        child: Text('months'),
                      ),
                      DropdownMenuItem(
                        value: RepeatFrequency.yearly,
                        child: Text('years'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _frequency = v!),
                  ),
                ),
              ],
            ),
            if (_frequency == RepeatFrequency.weekly) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                    FilterChip(
                      label: Text(dayNames[d - 1]),
                      selected: _weekdays.contains(d),
                      onSelected: (v) => setState(
                        () => v ? _weekdays.add(d) : _weekdays.remove(d),
                      ),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'No day selected: repeats on the start date\'s day.',
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Ends', style: Theme.of(context).textTheme.titleSmall),
            RadioGroup<_End>(
              groupValue: _end,
              onChanged: (v) => setState(() => _end = v!),
              child: Column(
                children: [
                  const RadioListTile<_End>(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Never'),
                    value: _End.never,
                  ),
                  RadioListTile<_End>(
                    contentPadding: EdgeInsets.zero,
                    title: Text('On ${DateFormat.yMMMd().format(_until)}'),
                    value: _End.onDate,
                    secondary: TextButton(
                      onPressed: _pickUntil,
                      child: const Text('Change'),
                    ),
                  ),
                  RadioListTile<_End>(
                    contentPadding: EdgeInsets.zero,
                    title: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 4,
                      children: [
                        const Text('After'),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 56,
                          child: TextField(
                            controller: _count,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(isDense: true),
                            onTap: () => setState(() => _end = _End.afterCount),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('times'),
                      ],
                    ),
                    value: _End.afterCount,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _valid ? () => Navigator.pop(context, _build()) : null,
          child: const Text('Done'),
        ),
      ],
    );
  }
}
