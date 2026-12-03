import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/clock/presentation/clock_screen.dart';
import 'package:planner/features/clock/presentation/flip_digits.dart';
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

  testWidgets('hour, minute and second flip cards, next event under date', (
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

    expect(find.byType(FlipPair), findsNWidgets(3));
    expect(find.textContaining('Dentist'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('cards are centered and square', (tester) async {
    await pump(tester, const [], DateTime(2099, 1, 1, 9, 5, 7));
    final cards = find.byType(FlipPair);
    final hour = tester.getRect(cards.at(0));
    final minute = tester.getRect(cards.at(1));
    expect(hour.width, hour.height);
    expect((hour.center.dy - minute.center.dy).abs(), lessThan(1));
    final screenCenter = const Offset(500, 300);
    final mid = Offset((hour.left + minute.right) / 2, hour.center.dy);
    expect((mid - screenCenter).distance, lessThan(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a changed value flips (animation runs)', (tester) async {
    var now = DateTime(2099, 1, 1, 9, 5, 7);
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
    final before = find.byType(Transform).evaluate().length;
    now = DateTime(2099, 1, 1, 9, 5, 8);
    await tester.pump(const Duration(seconds: 1)); // timer tick -> setState
    await tester.pump(const Duration(milliseconds: 150)); // mid-flip
    expect(find.byType(Transform).evaluate().length, greaterThan(before));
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

  testWidgets('portrait: cards stack and still fit', (tester) async {
    await pump(
      tester,
      const [],
      DateTime(2099, 1, 1, 9, 5, 7),
      size: const Size(400, 900),
    );
    final cards = find.byType(FlipPair);
    final a = tester.getRect(cards.at(0));
    final b = tester.getRect(cards.at(1));
    expect(b.top, greaterThan(a.bottom));
    expect(a.left, greaterThanOrEqualTo(0));
    expect(a.right, lessThanOrEqualTo(400));
    await tester.pumpWidget(const SizedBox());
  });
}
