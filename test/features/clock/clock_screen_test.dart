import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/clock/presentation/clock_screen.dart';
import 'package:planner/features/clock/domain/upcoming.dart';
import 'package:planner/features/clock/presentation/flip_card.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/providers/task_providers.dart';

import 'package:planner/features/settings/presentation/settings_providers.dart';

import '../../support/fake_focus_audio.dart';
import '../../support/fake_media.dart';
import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';
import '../../support/task_builders.dart';

void main() {
  late FakeFocusAudio audio;

  Future<void> pump(
    WidgetTester tester,
    List<Task> tasks,
    DateTime now, {
    Size size = const Size(1000, 600),
    DateTime Function()? clock,
  }) async {
    audio = FakeFocusAudio();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allTasksProvider.overrideWith((ref) => Stream.value(tasks)),
          focusAudioProvider.overrideWithValue(audio),
          focusSongStoreProvider.overrideWithValue(MemoryFocusSongStore()),
          userMediaProvider.overrideWithValue(FakeUserMedia()),
        ],
        child: MaterialApp(home: ClockScreen(clock: clock ?? () => now)),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  FlipCard card(WidgetTester tester, int i) =>
      tester.widgetList<FlipCard>(find.byType(FlipCard)).elementAt(i);

  testWidgets('hour, minute and seconds on flip cards, free time below', (
    tester,
  ) async {
    final now = DateTime(2099, 1, 1, 14, 30, 15);
    await pump(tester, [
      oneOff(
        'a',
        due: DateTime(2099, 1, 1, 13, 30),
        hasTime: true,
        title: 'Lunch',
      ),
      oneOff(
        't',
        due: DateTime(2099, 1, 1, 16),
        hasTime: true,
        title: 'Dentist',
      ),
    ], now);

    expect(
      [for (var i = 0; i < 3; i++) card(tester, i).text],
      ['02', '30', '15'],
    );
    expect(card(tester, 0).fill, closeTo(0.504, 0.001));
    expect(card(tester, 1).fill, 0.25);
    expect(find.text('January 1'), findsOneWidget);
    expect(find.text('Thursday'), findsOneWidget);
    expect(find.text('PM'), findsOneWidget);
    expect(find.textContaining('Free for 1 h 2'), findsOneWidget);
    expect(find.textContaining(RegExp(r'Dentist at 4:00\sPM')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a new minute flips the card: both numbers show on the way', (
    tester,
  ) async {
    var now = DateTime(2099, 1, 1, 9, 5, 59);
    await pump(tester, const [], now, clock: () => now);
    expect(find.text('05'), findsNWidgets(2)); // upper and lower half
    now = DateTime(2099, 1, 1, 9, 6);
    await tester.pump(const Duration(seconds: 1)); // timer tick
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('05'), findsNWidgets(2)); // falling leaf, lower half
    expect(find.text('06'), findsOneWidget); // upper half
    await tester.pump(const Duration(milliseconds: 850));
    expect(find.text('05'), findsNothing);
    expect(find.text('06'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  test('free time: last thing to the next one, else the end of the day', () {
    final tasks = [
      oneOff('a', due: DateTime(2099, 1, 1, 9), hasTime: true),
      oneOff('b', due: DateTime(2099, 1, 1, 12), hasTime: true),
      oneOff('c', due: DateTime(2099, 1, 1)), // no time
    ];
    final x = freeWindow(tasks, DateTime(2099, 1, 1, 10), endOfDay: 1350)!;
    expect((x.from.hour, x.to.hour, x.next?.task.id), (9, 12, 'b'));
    final y = freeWindow(tasks, DateTime(2099, 1, 1, 13), endOfDay: 1350)!;
    expect((y.from.hour, y.to.hour, y.to.minute, y.next), (12, 22, 30, null));
    final z = freeWindow(tasks, DateTime(2099, 1, 1, 7), endOfDay: 1350)!;
    expect(z.from.hour, 6);
    expect(freeWindow(tasks, DateTime(2099, 1, 1, 23), endOfDay: 1350), isNull);
  });

  testWidgets('black or the colours of the app, and it is kept', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Focus clock');
    expect(card(tester, 0).look, FlipLook.black);
    await tester.tap(find.byTooltip('Use the app colours'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(card(tester, 0).look, isNot(FlipLook.black));
    await tester.tap(find.byTooltip('Leave focus mode'));
    await tester.pumpAndSettle();
    await openFromDrawer(tester, 'Focus clock');
    expect(card(tester, 0).look, isNot(FlipLook.black));
    await app.shutDown(tester);
  });

  testWidgets('starts, shows and saves the timer of the Pomodoro page', (
    tester,
  ) async {
    var now = DateTime(2099, 1, 1, 10);
    final app = TestApp(focusNow: () => now);
    await app.pump(tester);
    // The Pomodoro page was never opened.
    await openFromDrawer(tester, 'Focus clock');
    await tester.tap(find.text('Start 25 min'));
    await tester.pump(const Duration(milliseconds: 50));
    now = now.add(const Duration(minutes: 7));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect((card(tester, 0).text, card(tester, 1).text), ('18', '00'));
    expect(card(tester, 0).fill, closeTo(0.28, 0.001));
    expect(find.text('Round 1 of 4'), findsOneWidget);
    expect(find.textContaining(RegExp(r'Break at 10:25\sAM')), findsOneWidget);

    await tester.tap(find.text('Stop and save'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Start 25 min'), findsOneWidget);
    final saved = await tester.runAsync(
      () => app.db.select(app.db.focusSessions).get(),
    );
    expect(saved!.single.seconds, 7 * 60);
    await app.shutDown(tester);
  });

  testWidgets('a finished block turns into the break, which can be skipped', (
    tester,
  ) async {
    var now = DateTime(2099, 1, 1, 10);
    final app = TestApp(focusNow: () => now);
    await app.pump(tester);
    await openFromDrawer(tester, 'Focus clock');
    await tester.tap(find.text('Start 25 min'));
    await tester.pump(const Duration(milliseconds: 50));
    now = now.add(const Duration(minutes: 25));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1)); // the notice closes
    }
    expect(find.text('Break'), findsOneWidget);
    if (find.text('Skip break').hitTestable().evaluate().isEmpty) {
      await tester.tapAt(const Offset(200, 200));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(find.text('Skip break'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Start 25 min'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('modes play looping music; the clock mode is silent', (
    tester,
  ) async {
    await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7));
    await tester.tap(find.text('Calm'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.log, contains('play audio/focus_meditation.wav'));
    await tester.tap(find.byTooltip('Pause music'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.log.last, 'pause');
    await tester.tap(find.text('Study'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.log.last, 'play audio/focus_study.wav');
    await tester.tap(find.text('Clock'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.log.last, 'stop');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('controls hide after a few seconds and tap brings them back', (
    tester,
  ) async {
    await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7));
    expect(find.byTooltip('Leave focus mode'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    final opacity = tester.widget<AnimatedOpacity>(
      find.byKey(const Key('controls')),
    );
    expect(opacity.opacity, 0);
    await tester.tapAt(const Offset(500, 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<AnimatedOpacity>(find.byKey(const Key('controls'))).opacity,
      1,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('portrait and a tiny screen at 200% text: no overflow', (
    tester,
  ) async {
    for (final size in const [Size(400, 900), Size(320, 568), Size(568, 320)]) {
      await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7), size: size);
      for (final f in find.byType(FlipCard).evaluate()) {
        final r = tester.getRect(find.byWidget(f.widget));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
      }
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
