import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/date_time_popup.dart';
import 'package:planner/core/widgets/popup.dart';

void main() {
  Object? result;

  Future<void> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext) show, {
    Size size = const Size(1200, 800),
    double scale = 1,
    bool h24 = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    result = 'open';
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            alwaysUse24HourFormat: h24,
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async => result = await show(context),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Future<Object?> form(BuildContext c) => showPopup<void>(
    c,
    form: true,
    builder: (_) => const Popup(title: 'Form', children: [TextField()]),
  );
  Future<Object?> list(BuildContext c) =>
      showPopup<void>(c, builder: (_) => const Popup(title: 'List'));

  testWidgets('a box in the middle on a tablet, at the bottom on a phone', (
    tester,
  ) async {
    Finder panel() => find
        .descendant(of: find.byType(Popup), matching: find.byType(Material))
        .first;
    await open(tester, list);
    expect(tester.getCenter(panel()).dy, closeTo(400, 2));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(Popup), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, list, size: const Size(390, 844));
    expect(tester.getBottomLeft(panel()), const Offset(8, 836));
  });

  for (final size in const [Size(1200, 800), Size(390, 844)]) {
    testWidgets('a tap outside closes a list, never a form ($size)', (
      tester,
    ) async {
      await open(tester, list, size: size);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('List'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await open(tester, form, size: size);
      await tester.enterText(find.byType(TextField), 'typed');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('typed'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsNothing);
    });
  }

  testWidgets('a question answers yes or no', (tester) async {
    Future<Object?> ask(BuildContext c) => askPopup(
      c,
      icon: Icons.delete,
      title: 'Delete it?',
      message: 'Gone for good.',
      confirm: 'Delete',
      danger: true,
    );
    for (final (label, answer) in const [('Cancel', false), ('Delete', true)]) {
      await open(tester, ask);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(result, answer);
    }
  });

  group('date', () {
    Future<Object?> pick(BuildContext c) => pickDate(
      c,
      initial: DateTime(2027, 1, 14),
      first: DateTime(2020),
      last: DateTime(2036, 12, 31),
      quick: true,
    );

    testWidgets('tap a day, then the button with that day', (tester) async {
      await open(tester, pick);
      // Weeks start on Monday.
      expect(
        tester.getCenter(find.text('11')).dx,
        lessThan(tester.getCenter(find.text('17')).dx),
      );
      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(result, DateTime(2027, 1, 20));
    });

    testWidgets('today with one tap', (tester) async {
      await open(tester, pick);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      final n = DateTime.now();
      expect(result, DateTime(n.year, n.month, n.day));
    });

    testWidgets('a start outside the range is moved into it', (tester) async {
      await open(
        tester,
        (c) => pickDate(
          c,
          initial: DateTime(2010),
          first: DateTime(2020, 5, 3),
          last: DateTime(2021),
        ),
      );
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(result, DateTime(2020, 5, 3));
    });
  });

  group('time', () {
    Future<Object?> pick(BuildContext c) => pickTime(c, minutes: 20 * 60 + 47);

    testWidgets('keeps the minutes it starts with', (tester) async {
      await open(tester, pick);
      expect(find.text('8:47 PM'), findsOneWidget);
      await tester.tap(find.text('8:47 PM'));
      await tester.pumpAndSettle();
      expect(result, 20 * 60 + 47);
    });

    testWidgets('turning the wheels changes hour, minute and half', (
      tester,
    ) async {
      await open(tester, pick);
      final row = tester
          .widget<CupertinoPicker>(find.byType(CupertinoPicker).first)
          .itemExtent;
      Future<void> turn(int wheel, int steps) async {
        await tester.timedDrag(
          find.byType(CupertinoPicker).at(wheel),
          Offset(0, -row * steps),
          const Duration(seconds: 1),
        );
        await tester.pumpAndSettle();
      }

      await turn(0, 1);
      expect(find.text('9:47 PM'), findsOneWidget);
      await turn(1, -2);
      expect(find.text('9:45 PM'), findsOneWidget);
      await turn(2, -1);
      expect(find.text('9:45 AM'), findsOneWidget);
    });

    testWidgets('24 hours when the phone uses them', (tester) async {
      await open(tester, pick, h24: true);
      expect(find.byType(CupertinoPicker), findsNWidgets(2));
      expect(find.text('20:47'), findsOneWidget);
    });
  });

  testWidgets('everything fits a small phone with the largest text', (
    tester,
  ) async {
    final shows = <Future<Object?> Function(BuildContext)>[
      (c) => askPopup(
        c,
        icon: Icons.delete,
        title: 'Replace all data?',
        message: 'A long explanation of what happens now. ' * 4,
        confirm: 'Replace',
      ),
      (c) => pickDate(
        c,
        initial: DateTime(2027, 5, 31),
        first: DateTime(2020),
        last: DateTime(2036),
        quick: true,
      ),
      (c) => pickTime(c, minutes: 600),
      (c) => showPopup<void>(
        c,
        builder: (_) => Popup(
          title: 'A long name of a goal that needs two lines',
          side: PopupDeleteButton(onPressed: () {}),
          main: FilledButton(onPressed: () {}, child: const Text('Save it')),
          children: [
            PopupRow(
              icon: Icons.bed,
              title: 'Bedtime last night',
              value: '11:15 PM',
              onTap: () {},
            ),
            PopupOption(title: 'Finish steps', selected: true, onTap: () {}),
            PopupDays(isOn: (i) => i < 5, onTap: (_, _) {}),
            PopupStepper(
              value: const TextField(),
              note: 'pages',
              onLess: () {},
              onMore: () {},
            ),
            const PopupPair(TextField(), TextField()),
          ],
        ),
      ),
    ];
    for (final show in shows) {
      for (final size in const [Size(320, 568), Size(640, 320)]) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, show, size: size, scale: 2);
        expect(find.byType(Popup), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
