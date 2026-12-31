import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/popup.dart';
import '../../../../core/widgets/date_time_popup.dart';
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
    final picked = await pickDate(
      context,
      title: 'Repeat until',
      initial: _until,
      first: first,
      last: DateTime(first.year + 20),
    );
    if (picked != null) setState(() => _until = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Popup(
      title: 'Custom repeat',
      main: FilledButton(
        onPressed: _valid ? () => Navigator.pop(context, _build()) : null,
        child: const Text('Done'),
      ),
      children: [
        PopupPair(
          TextField(
            controller: _interval,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Every'),
            onChanged: (_) => setState(() {}),
          ),
          DropdownButtonFormField<RepeatFrequency>(
            isExpanded: true,
            initialValue: _frequency,
            borderRadius: BorderRadius.circular(18),
            decoration: const InputDecoration(labelText: 'Period'),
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
        if (_frequency == RepeatFrequency.weekly) ...[
          const SizedBox(height: 14),
          PopupDays(
            isOn: (i) => _weekdays.contains(i + 1),
            onTap: (i, on) => setState(
              () => on ? _weekdays.add(i + 1) : _weekdays.remove(i + 1),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'No day selected: repeats on the start date\'s day.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const PopupLabel('Ends'),
        PopupOption(
          title: 'Never',
          selected: _end == _End.never,
          onTap: () => setState(() => _end = _End.never),
        ),
        PopupOption(
          title: 'On a date',
          selected: _end == _End.onDate,
          onTap: () => setState(() => _end = _End.onDate),
        ),
        if (_end == _End.onDate)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(DateFormat.yMMMd().format(_until)),
              onPressed: _pickUntil,
            ),
          ),
        PopupOption(
          title: 'After a number of times',
          selected: _end == _End.afterCount,
          onTap: () => setState(() => _end = _End.afterCount),
        ),
        if (_end == _End.afterCount)
          TextField(
            controller: _count,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Times'),
            onChanged: (_) => setState(() {}),
          ),
      ],
    );
  }
}
