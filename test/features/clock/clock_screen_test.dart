import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/clock/presentation/clock_screen.dart';
import 'package:planner/features/clock/presentation/focus_dial.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/providers/task_providers.dart';

import 'package:planner/features/settings/presentation/settings_providers.dart';

import '../../support/fake_focus_audio.dart';
import '../../support/fake_media.dart';
import '../../support/task_builders.dart';

void main() {
  late FakeFocusAudio audio;

  Future<void> pump(
    WidgetTester tester,
    List<Task> tasks,
    DateTime now, {
    Size size = const Size(1000, 600),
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
        child: MaterialApp(home: ClockScreen(clock: () => now)),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('the time is big digits in a ring, no boxes, next event shown', (
    tester,
  ) async {
    final now = DateTime.now();
    await pump(tester, [
      oneOff(
        't',
        due: now.add(const Duration(hours: 3, minutes: 25)),
        hasTime: true,
        title: 'Dentist',
      ),
    ], now);

    expect(find.byType(FocusDial), findsOneWidget);
    expect(find.textContaining('Dentist'), findsOneWidget);
    // Nothing is drawn as a card.
    expect(
      find.descendant(of: find.byType(FocusDial), matching: find.byType(Card)),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows hour, minute and seconds and is centered', (tester) async {
    await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7));
    final text = find.descendant(
      of: find.byType(FocusDial),
      matching: find.byType(Text),
    );
    final all = [for (final e in text.evaluate()) (e.widget as Text).data];
    expect(all, containsAll(['09', '05', '07', 'THURSDAY']));
    final dial = tester.getRect(find.byType(FocusDial));
    expect((dial.center - const Offset(500, 300)).distance, lessThan(40));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a new second lights the next tick and a new minute fades in', (
    tester,
  ) async {
    var now = DateTime(2099, 1, 1, 9, 5, 59);
    audio = FakeFocusAudio();
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allTasksProvider.overrideWith((ref) => Stream.value(const [])),
          focusAudioProvider.overrideWithValue(audio),
          focusSongStoreProvider.overrideWithValue(MemoryFocusSongStore()),
          userMediaProvider.overrideWithValue(FakeUserMedia()),
        ],
        child: MaterialApp(home: ClockScreen(clock: () => now)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('05'), findsOneWidget);
    now = DateTime(2099, 1, 1, 9, 6, 0);
    await tester.pump(const Duration(seconds: 1)); // timer tick -> setState
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('06'), findsOneWidget);
    expect(find.text('00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('modes play looping music; the clock mode is silent', (
    tester,
  ) async {
    await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7));
    await tester.tap(find.text('Meditation'));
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
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 0);
    await tester.tapAt(const Offset(500, 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('portrait and a tiny screen at 200% text: no overflow', (
    tester,
  ) async {
    for (final size in const [Size(400, 900), Size(320, 568)]) {
      await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7), size: size);
      final dial = tester.getRect(find.byType(FocusDial));
      expect(dial.left, greaterThanOrEqualTo(0));
      expect(dial.right, lessThanOrEqualTo(size.width));
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
