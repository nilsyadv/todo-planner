import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPicker, FixedExtentScrollController;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'popup.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Picks a day between [first] and [last]. With [quick] it offers today,
/// tomorrow and next Monday as well.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String title = 'Pick a date',
  bool quick = false,
}) {
  final from = _day(first), to = _day(last);
  var day = _day(initial);
  if (day.isBefore(from)) day = from;
  if (day.isAfter(to)) day = to;
  return showPopup<DateTime>(
    context,
    builder: (_) => _DatePopup(
      title: title,
      initial: day,
      first: from,
      last: to,
      quick: quick,
    ),
  );
}

class _DatePopup extends StatefulWidget {
  const _DatePopup({
    required this.title,
    required this.initial,
    required this.first,
    required this.last,
    required this.quick,
  });

  final String title;
  final DateTime initial, first, last;
  final bool quick;

  @override
  State<_DatePopup> createState() => _DatePopupState();
}

class _DatePopupState extends State<_DatePopup> {
  late DateTime _picked = widget.initial;

  /// Goes up with a quick choice: the calendar starts again on that month.
  int _jumps = 0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final now = _day(DateTime.now());
    final choices = [
      ('Today', now),
      ('Tomorrow', DateTime(now.year, now.month, now.day + 1)),
      ('Monday', DateTime(now.year, now.month, now.day + 8 - now.weekday)),
    ];
    // On a Sunday tomorrow is the Monday.
    if (now.weekday == DateTime.sunday) choices.removeLast();
    return Popup(
      title: widget.title,
      main: FilledButton(
        onPressed: () => Navigator.pop(context, _picked),
        child: Text(
          _picked.year == now.year
              ? DateFormat.MMMMEEEEd().format(_picked)
              : DateFormat.yMMMMEEEEd().format(_picked),
          textAlign: TextAlign.center,
        ),
      ),
      children: [
        if (widget.quick)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, day) in choices)
                if (!day.isBefore(widget.first) && !day.isAfter(widget.last))
                  ChoiceChip(
                    label: Text(name),
                    selected: _picked == day,
                    onSelected: (_) => setState(() {
                      _picked = day;
                      _jumps++;
                    }),
                  ),
            ],
          ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Localizations.override(
            context: context,
            delegates: const [_MondayFirst()],
            child: Theme(
              data: t.copyWith(
                datePickerTheme: DatePickerThemeData(
                  dayShape: const WidgetStatePropertyAll(CircleBorder()),
                  todayBorder: BorderSide(color: scheme.primary),
                  weekdayStyle: t.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                iconButtonTheme: IconButtonThemeData(
                  style: IconButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                  ),
                ),
              ),
              child: CalendarDatePicker(
                key: ValueKey(_jumps),
                initialDate: _picked,
                firstDate: widget.first,
                lastDate: widget.last,
                onDateChanged: (d) => setState(() => _picked = _day(d)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Weeks start on Monday everywhere in the app.
class _MondayFirst extends LocalizationsDelegate<MaterialLocalizations> {
  const _MondayFirst();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _MondayLocalizations());

  @override
  bool shouldReload(_MondayFirst old) => false;
}

class _MondayLocalizations extends DefaultMaterialLocalizations {
  const _MondayLocalizations();

  @override
  int get firstDayOfWeekIndex => 1;
}

/// Picks a time of day, in minutes after midnight, with turning wheels (12 or
/// 24 hours, as the phone is set).
Future<int?> pickTime(
  BuildContext context, {
  required int minutes,
  String title = 'Pick a time',
}) => showPopup<int>(
  context,
  // A swipe down turns a wheel; it must not close the popup.
  form: true,
  builder: (_) => _TimePopup(title: title, minutes: minutes),
);

class _TimePopup extends StatefulWidget {
  const _TimePopup({required this.title, required this.minutes});

  final String title;
  final int minutes;

  @override
  State<_TimePopup> createState() => _TimePopupState();
}

class _TimePopupState extends State<_TimePopup> {
  late int _hour = widget.minutes ~/ 60;
  late int _minute = widget.minutes % 60;
  FixedExtentScrollController? _hours;
  late final _minutes = FixedExtentScrollController(initialItem: _minute);
  late final _half = FixedExtentScrollController(initialItem: _hour ~/ 12);
  late bool _long;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _long = MediaQuery.alwaysUse24HourFormatOf(context);
    _hours ??= FixedExtentScrollController(
      initialItem: _long ? _hour : _hour % 12,
    );
  }

  @override
  void dispose() {
    _hours?.dispose();
    _minutes.dispose();
    _half.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final row = MediaQuery.textScalerOf(context).scale(26).clamp(26, 40) + 22.0;

    Widget wheel(
      String name,
      FixedExtentScrollController controller,
      List<String> items,
      int selected,
      ValueChanged<int> onPick, {
      bool looping = true,
    }) => Expanded(
      child: Semantics(
        label: name,
        child: CupertinoPicker(
          scrollController: controller,
          itemExtent: row,
          diameterRatio: 1.6,
          squeeze: 1,
          looping: looping,
          selectionOverlay: null,
          onSelectedItemChanged: (i) => setState(() => onPick(i)),
          children: [
            for (final (i, x) in items.indexed)
              Center(
                child: Text(
                  x,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: t.textTheme.titleLarge?.copyWith(
                    fontSize: i == selected ? 26 : 21,
                    fontWeight: i == selected
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: i == selected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return Popup(
      title: widget.title,
      main: FilledButton(
        onPressed: () => Navigator.pop(context, _hour * 60 + _minute),
        child: Text(TimeOfDay(hour: _hour, minute: _minute).format(context)),
      ),
      children: [
        SizedBox(
          height: row * 3.6,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: row,
                decoration: BoxDecoration(
                  color: popupColors(t).field,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              Row(
                children: [
                  wheel(
                    'Hour',
                    _hours!,
                    _long
                        ? [for (var h = 0; h < 24; h++) '$h'.padLeft(2, '0')]
                        : [for (var h = 0; h < 12; h++) '${h == 0 ? 12 : h}'],
                    _long ? _hour : _hour % 12,
                    (i) => _hour = _long ? i : _hour ~/ 12 * 12 + i,
                  ),
                  wheel(
                    'Minute',
                    _minutes,
                    [for (var m = 0; m < 60; m++) '$m'.padLeft(2, '0')],
                    _minute,
                    (i) => _minute = i,
                  ),
                  if (!_long)
                    wheel(
                      'AM or PM',
                      _half,
                      const ['AM', 'PM'],
                      _hour ~/ 12,
                      (i) => _hour = i * 12 + _hour % 12,
                      looping: false,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
