import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as rp;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../../clock/data/focus_audio.dart';
import '../data/drift_focus_repository.dart';
import '../domain/pomodoro.dart';

part 'focus_providers.g.dart';

@Riverpod(keepAlive: true)
FocusRepository focusRepository(Ref ref) =>
    DriftFocusRepository(ref.watch(appDatabaseProvider));

/// task id -> total focus seconds.
@riverpod
Stream<Map<String, int>> focusSecondsByTask(Ref ref) =>
    ref.watch(focusRepositoryProvider).watchSecondsByTask();

/// The running Pomodoro block or break: time left ("24:10") and whether it is
/// focus time. Null when nothing runs. The timer page writes it; the
/// navigation and the focus clock read it.
final pomodoroRunProvider =
    rp.Provider<ValueNotifier<({String left, bool focus})?>>((ref) {
      final run = ValueNotifier<({String left, bool focus})?>(null);
      ref.onDispose(run.dispose);
      return run;
    });

/// The Pomodoro page's timer, for the Focus clock: it shows the block that
/// runs and can start or stop it. There is only one timer in the app.
class FocusTimerLink extends ChangeNotifier {
  /// Null while the Pomodoro page is not there.
  Pomodoro? timer;
  String? taskId;

  /// The round that runs or comes next, 1 to [roundsPerSet].
  int round = 1;

  /// Start (or go on), stop and save, end the break.
  VoidCallback? start, stop, skipBreak;

  void changed() => notifyListeners();
}

final focusTimerLinkProvider = rp.Provider<FocusTimerLink>((ref) {
  final link = FocusTimerLink();
  ref.onDispose(link.dispose);
  return link;
});

/// The time the Pomodoro timer runs on (tests move it).
final focusClockProvider = rp.Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// Sound of a Pomodoro block. Not the player of the Focus clock, which stops
/// its music when it closes.
final pomodoroAudioProvider = rp.Provider<FocusAudio>((ref) {
  final audio = AudioPlayersFocusAudio();
  ref.onDispose(audio.dispose);
  return audio;
});

/// True while the Focus clock is open: it has music of its own.
final focusClockOpenProvider = rp.Provider<ValueNotifier<bool>>((ref) {
  final open = ValueNotifier(false);
  ref.onDispose(open.dispose);
  return open;
});

/// task id -> focus blocks planned on a day (yyyy-MM-dd).
final focusPlanProvider = rp.StreamProvider.autoDispose
    .family<Map<String, int>, String>(
      (ref, day) => ref.watch(focusRepositoryProvider).watchPlan(day),
    );

/// Focus sessions that started in the week of `monday`.
final focusWeekProvider = rp.StreamProvider.autoDispose
    .family<List<FocusSession>, DateTime>(
      (ref, monday) => ref
          .watch(focusRepositoryProvider)
          .watchBetween(
            monday,
            DateTime(monday.year, monday.month, monday.day + 7),
          ),
    );
