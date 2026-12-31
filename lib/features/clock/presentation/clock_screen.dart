import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../focus/domain/pomodoro.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../focus_blocking/domain/focus_block.dart';
import '../../focus_blocking/presentation/focus_block_providers.dart';
import '../../home/domain/day_plan.dart' show defaultBedMinutes;
import '../../settings/domain/app_settings.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart';
import '../../../core/tenancy/tenant_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/focus_audio.dart';
import '../data/focus_song_store.dart';
import '../domain/focus_mode.dart';
import '../domain/upcoming.dart';
import 'flip_card.dart';

part 'clock_screen.g.dart';

/// Next few timed events, recomputed when tasks change.
@riverpod
Future<List<DayEntry>> upcoming(Ref ref) async {
  final tasks = await ref.watch(allTasksProvider.future);
  return upcomingEntries(tasks, DateTime.now());
}

@Riverpod(keepAlive: true)
FocusSongStore focusSongStore(Ref ref) => PrefsFocusSongStore(
  prefix: ref.watch(currentTenantProvider)?.prefix ?? 'u.none.',
);

@Riverpod(keepAlive: true)
FocusAudio focusAudio(Ref ref) {
  final audio = AudioPlayersFocusAudio();
  ref.onDispose(audio.dispose);
  return audio;
}

/// Focus mode: the whole screen is a clock (system bars hidden, screen kept
/// on): two flip cards whose digits fill up as the minute and the hour pass,
/// and a line to the next task of today. While a Pomodoro block runs the cards
/// show its time left. Pick Study, Gym or Calm for looping music. Tap anywhere
/// to show or hide the controls.
class ClockScreen extends ConsumerStatefulWidget {
  const ClockScreen({super.key, this.clock});

  /// Tests pass a fixed time.
  final DateTime Function()? clock;

  @override
  ConsumerState<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends ConsumerState<ClockScreen> {
  Timer? _timer;
  Timer? _hideTimer;
  late DateTime _now = _read();
  FocusMode _mode = FocusMode.clock;
  bool _playing = false;
  bool _controls = true;
  late final FocusAudio _audio;
  late final FocusSongStore _songs;
  late final FocusBlocker _blocker;
  late final ValueNotifier<({String left, bool focus})?> _pomodoro;
  late final ValueNotifier<bool> _open;
  late final FocusTimerLink _link;
  String? _customSong; // path for the current mode, if the person chose one

  DateTime _read() => widget.clock?.call() ?? ref.read(focusClockProvider)();

  @override
  void initState() {
    super.initState();
    // Captured here: reading providers in dispose is not allowed.
    _audio = ref.read(focusAudioProvider);
    _songs = ref.read(focusSongStoreProvider);
    _blocker = ref.read(focusBlockerProvider);
    _pomodoro = ref.read(pomodoroRunProvider);
    _open = ref.read(focusClockOpenProvider)..value = true;
    _link = ref.read(focusTimerLinkProvider);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    unawaited(_keepAwake(true));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = _read();
      setState(() => _now = now);
      final first = ref.read(upcomingProvider).value?.firstOrNull;
      if (first != null && !first.at.isAfter(now)) {
        ref.invalidate(upcomingProvider);
      }
    });
    _scheduleHide();
  }

  Future<void> _keepAwake(bool on) async {
    try {
      await (on ? WakelockPlus.enable() : WakelockPlus.disable());
    } catch (_) {}
  }

  /// A running Pomodoro block keeps its own app blocking.
  void _endBlocking() {
    if (_pomodoro.value?.focus ?? false) return;
    unawaited(_blocker.end());
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _scheduleHide();
  }

  Future<void> _startTrack() async {
    final asset = _mode.asset;
    if (asset == null) return;
    final custom = _customSong;
    if (custom != null) {
      await _audio.playFile(custom);
    } else {
      await _audio.play(asset);
    }
  }

  Future<void> _setMode(FocusMode mode) async {
    setState(() => _mode = mode);
    // Study, gym and calm are focus time: cover the chosen apps.
    // (Nothing happens unless it is switched on in Settings > Focus blocking.)
    if (mode == FocusMode.clock) {
      _endBlocking();
    } else {
      unawaited(_beginBlocking());
    }
    final song = await _songs.load(mode.name);
    if (!mounted) return;
    _customSong = song;
    if (mode.asset == null) {
      await _audio.stop();
      if (mounted) setState(() => _playing = false);
    } else {
      await _startTrack();
      if (mounted) setState(() => _playing = true);
    }
    _scheduleHide();
  }

  /// Lets the person play their own song in this mode.
  Future<void> _chooseSong() async {
    final media = ref.read(userMediaProvider);
    final path = await media.pickAudio(
      'song-${ref.read(currentTenantProvider)?.key ?? 'x'}-${_mode.name}',
    );
    if (path == null || !mounted) return;
    await _songs.save(_mode.name, path);
    if (!mounted) return;
    setState(() => _customSong = path);
    await _startTrack();
    if (mounted) setState(() => _playing = true);
    _scheduleHide();
  }

  Future<void> _useBuiltIn() async {
    final media = ref.read(userMediaProvider);
    await media.delete(_customSong);
    await _songs.save(_mode.name, null);
    if (!mounted) return;
    setState(() => _customSong = null);
    await _startTrack();
    if (mounted) setState(() => _playing = true);
  }

  Future<void> _togglePlay() async {
    final asset = _mode.asset;
    if (asset == null) return;
    if (_playing) {
      await _audio.pause();
    } else {
      await _audio.resume();
      // Nothing loaded yet (first press after choosing the mode silently).
    }
    setState(() => _playing = !_playing);
    _scheduleHide();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _hideTimer?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (_pomodoro.value == null) unawaited(_keepAwake(false));
    unawaited(_audio.stop());
    _open.value = false;
    _endBlocking();
    super.dispose();
  }

  Future<BlockStart> _beginBlocking() async {
    final result = await _blocker.begin(BlockSource.clock);
    if (mounted) setState(() {});
    return result;
  }

  /// The switch blocks (or frees) the chosen apps right now.
  Future<void> _setBlocking(bool on) async {
    _scheduleHide();
    final c = ref.read(appSettingsControllerProvider.notifier);
    final apps = ref.read(appSettingsControllerProvider).value?.blockedApps;
    if (on && (apps?.isEmpty ?? true)) {
      await context.push<void>('/focus-blocking');
      return;
    }
    if (on) await c.setFocusBlocking(true);
    await c.setBlockWithClock(on);
    if (_pomodoro.value != null) await c.setBlockWithPomodoro(on);
    if (!mounted) return;
    if (!on) {
      await _blocker.end();
      if (mounted) setState(() {});
      return;
    }
    final result = await _beginBlocking();
    if (!mounted) return;
    if (result == BlockStart.needsPermission) {
      await context.push<void>('/focus-blocking');
    } else if (result == BlockStart.failed) {
      await showNoticePopup(context, 'Could not start focus blocking.');
    }
  }

  void _pressTimer() {
    final timer = _link.timer;
    if (timer == null) return;
    if (!timer.running) {
      _link.start?.call();
    } else if (timer.phase == PomodoroPhase.rest) {
      _link.skipBreak?.call();
    } else {
      _link.stop?.call();
      // Stopping frees the apps; these modes keep them covered.
      if (_mode != FocusMode.clock) unawaited(_beginBlocking());
    }
    setState(() {});
    _scheduleHide();
  }

  void _swapLook(bool black) {
    unawaited(
      ref.read(appSettingsControllerProvider.notifier).setClockBlack(!black),
    );
    _scheduleHide();
  }

  _Face _face(AppSettings settings, List<Task> tasks) {
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final time = use24 ? DateFormat.Hm() : DateFormat.jm();
    String two(int n) => n.toString().padLeft(2, '0');
    final now = _now;
    final timer = _link.timer;
    if (timer != null && timer.running) {
      final focus = timer.phase == PomodoroPhase.focus;
      final left = timer.remaining;
      // Rounded up, like on the Pomodoro page.
      final s = (left.inMilliseconds / 1000).ceil();
      final length = focus ? timer.focusLength : timer.restLength;
      final ends = now.add(left);
      final task = tasks.where((t) => t.id == _link.taskId).firstOrNull;
      return _Face(
        a: two(s ~/ 60),
        b: two(s % 60),
        fillA: timer.progress.clamp(0, 1),
        fillB: 0,
        labelA: focus ? task?.title ?? 'Focus time' : 'Break',
        labelB: focus
            ? 'Round ${_link.round} of $roundsPerSet'
            : 'Next: round ${_link.round}',
        footA: 'min left',
        footB: time.format(now),
        progress: timer.progress.clamp(0, 1),
        left: time.format(ends.subtract(length)),
        right: '${focus ? 'Break' : 'Next round'} at ${time.format(ends)}',
        spoken:
            '${s ~/ 60} minutes left, ${focus ? task?.title ?? 'focus' : 'break'}',
      );
    }
    final hour = use24 ? now.hour : (now.hour % 12 == 0 ? 12 : now.hour % 12);
    final free = freeWindow(tasks, now, endOfDay: defaultBedMinutes);
    final later = ref.watch(upcomingProvider).value?.firstOrNull;
    return _Face(
      a: two(hour),
      b: two(now.minute),
      seconds: two(now.second),
      fillA: (now.minute * 60 + now.second) / 3600,
      fillB: now.second / 60,
      labelA: DateFormat.MMMMd().format(now),
      labelB: DateFormat.EEEE().format(now),
      footA: use24 ? null : (now.hour < 12 ? 'AM' : 'PM'),
      progress: free == null
          ? null
          : now.difference(free.from).inSeconds /
                math.max(1, free.to.difference(free.from).inSeconds),
      left: free == null
          ? 'Nothing more today'
          : 'Free for ${TimeLeft.between(now, free.to).spoken}',
      right: free == null
          ? later == null
                ? null
                : '${later.task.title}, ${DateFormat.E().format(later.at)} '
                      '${time.format(later.at)}'
          : '${free.next?.task.title ?? 'Wind down'} at ${time.format(free.to)}',
      taskId: free == null ? later?.task.id : free.next?.task.id,
      spoken: '${time.format(now)}, ${DateFormat.MMMMEEEEd().format(now)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final tasks = ref.watch(allTasksProvider).value ?? const <Task>[];
    // Keeps the count of rounds fresh: the Pomodoro page below is paused.
    if (_link.timer != null) {
      ref.watch(focusWeekProvider(startOfWeek(ref.watch(todayProvider))));
    }
    final black = settings.clockBlack;
    final look = black
        ? FlipLook.black
        : FlipLook.theme(Theme.of(context).colorScheme.primary, doneColor);
    final face = _face(settings, tasks);
    final timer = _link.timer;
    final timerLabel = timer == null
        ? null
        : timer.running
        ? (timer.phase == PomodoroPhase.focus ? 'Stop and save' : 'Skip break')
        : timer.remaining < timer.focusLength
        ? 'Go on, ${(timer.remaining.inSeconds / 60).ceil()} min left'
        : 'Start ${settings.focusMinutes} min';

    // The digits are huge already: big system text only has to stay readable
    // on the buttons.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        color: look.base,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth > box.maxHeight;
                  final short = box.maxHeight < 500;
                  final big = box.maxWidth >= 1180 && !short;
                  final controls = _Controls(
                    row: big || (short && wide),
                    big: big,
                    mode: _mode,
                    playing: _playing,
                    custom: _customSong != null,
                    black: black,
                    blocking: _blocker.running,
                    look: look,
                    timerLabel: timerLabel,
                    stop: timer?.running ?? false,
                    onMode: _setMode,
                    onPlay: _togglePlay,
                    onSong: _customSong == null ? _chooseSong : _useBuiltIn,
                    onLook: () => _swapLook(black),
                    onBlock: _setBlocking,
                    onTimer: _pressTimer,
                    onClose: () => context.pop(),
                  );
                  final fading = IgnorePointer(
                    ignoring: !_controls,
                    child: AnimatedOpacity(
                      key: const Key('controls'),
                      opacity: _controls ? 1 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: TickerMode(enabled: _controls, child: controls),
                    ),
                  );
                  final line = _TimeLine(
                    face: face,
                    look: look,
                    big: big,
                    onTask: face.taskId == null
                        ? null
                        : () => context.push('/tasks/${face.taskId}'),
                  );
                  // Moves a little every minute and dims while nobody touches
                  // it: a still picture can burn into an OLED screen.
                  final step = _now.minute % 4;
                  final cards = AnimatedOpacity(
                    opacity: _controls ? 1 : 0.82,
                    duration: const Duration(milliseconds: 600),
                    child: _Cards(face: face, look: look, row: wide),
                  );
                  return Transform.translate(
                    offset: Offset(step < 2 ? 0 : 3, step.isOdd ? 3 : 0),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: big ? 32 : 16,
                        vertical: big ? 28 : 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards),
                          SizedBox(height: big ? 24 : 14),
                          if (short && wide)
                            // No room for both.
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                IgnorePointer(
                                  ignoring: _controls,
                                  child: AnimatedOpacity(
                                    opacity: _controls ? 0 : 1,
                                    duration: const Duration(milliseconds: 250),
                                    child: line,
                                  ),
                                ),
                                fading,
                              ],
                            )
                          else ...[
                            line,
                            SizedBox(height: big ? 24 : 16),
                            fading,
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the cards and the line below them say.
class _Face {
  const _Face({
    required this.a,
    required this.b,
    this.seconds,
    required this.fillA,
    required this.fillB,
    required this.labelA,
    required this.labelB,
    this.footA,
    this.footB,
    required this.progress,
    required this.left,
    required this.right,
    this.taskId,
    required this.spoken,
  });

  /// The two numbers, and the little one. [seconds] is null for a timer.
  final String a, b;
  final String? seconds;
  final double fillA, fillB;
  final String labelA, labelB;
  final String? footA, footB;
  final double? progress;
  final String left;
  final String? right;

  /// The task named in [right].
  final String? taskId;

  /// For a screen reader.
  final String spoken;
}

/// The two flip cards, side by side or on top of each other.
class _Cards extends StatelessWidget {
  const _Cards({required this.face, required this.look, required this.row});

  final _Face face;
  final FlipLook look;
  final bool row;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final gap = box.maxWidth > 900 ? 20.0 : 10.0;
      final w = row ? (box.maxWidth - gap) / 2 : box.maxWidth;
      final h = row ? box.maxHeight : (box.maxHeight - gap) / 2;
      final font = math.max(10.0, math.min(w * 0.73, h * 0.84));
      final large = w > 480 && h > 420;
      final label = large
          ? 28.0
          : h < 200
          ? 13.0
          : 17.0;
      final x = large ? 36.0 : 18.0;
      final y = (h * 0.05).clamp(5.0, 32.0);
      Widget text(String? value, {required bool top, bool right = false}) =>
          value == null
          ? const SizedBox.shrink()
          : Positioned(
              left: right ? null : x,
              right: x,
              top: top ? y : null,
              bottom: top ? null : y,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: label,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            );
      final cards = [
        Stack(
          clipBehavior: Clip.none,
          children: [
            FlipCard(
              text: face.a,
              fill: face.fillA,
              look: look,
              width: w,
              height: h,
              fontSize: font,
            ),
            text(face.labelA, top: true),
            text(face.footA, top: false),
          ],
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            FlipCard(
              text: face.b,
              fill: face.fillB,
              look: look,
              width: w,
              height: h,
              fontSize: font,
              // The seconds of a timer change quietly.
              flips: face.seconds != null,
            ),
            text(face.labelB, top: true),
            text(face.footB, top: false, right: true),
            if (face.seconds != null)
              Positioned(
                right: x,
                bottom: large ? 20 : y * 0.65,
                child: FlipCard(
                  text: face.seconds!,
                  look: look,
                  width: large ? 104 : label * 2.8,
                  height: large ? 78 : label * 2,
                  fontSize: large ? 48 : label * 1.25,
                  small: true,
                ),
              ),
          ],
        ),
      ];
      return Semantics(
        label: face.spoken,
        child: ExcludeSemantics(
          child: Flex(
            direction: row ? Axis.horizontal : Axis.vertical,
            spacing: gap,
            children: cards,
          ),
        ),
      );
    },
  );
}

/// How much of the free time (or of the block) is gone, and what comes next.
class _TimeLine extends StatelessWidget {
  const _TimeLine({
    required this.face,
    required this.look,
    required this.big,
    required this.onTask,
  });

  final _Face face;
  final FlipLook look;
  final bool big;
  final VoidCallback? onTask;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: big ? 24 : 16,
      height: 1.25,
      color: const Color(0xFFDADDEC),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (face.progress != null) ...[
          LinearProgressIndicator(
            value: face.progress!.clamp(0, 1),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: look.accent,
            backgroundColor: Colors.white.withValues(alpha: 0.16),
          ),
          SizedBox(height: big ? 12 : 8),
        ],
        LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    face.left,
                    style: style.copyWith(
                      color: look.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (face.right != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
                  child: InkWell(
                    onTap: onTask,
                    borderRadius: BorderRadius.circular(8),
                    child: Text(
                      face.right!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.row,
    required this.big,
    required this.mode,
    required this.playing,
    required this.custom,
    required this.black,
    required this.blocking,
    required this.look,
    required this.timerLabel,
    required this.stop,
    required this.onMode,
    required this.onPlay,
    required this.onSong,
    required this.onLook,
    required this.onBlock,
    required this.onTimer,
    required this.onClose,
  });

  /// Everything on one line; else three lines.
  final bool row;
  final bool big;
  final FocusMode mode;
  final bool playing, custom, black, blocking;
  final FlipLook look;
  final String? timerLabel;
  final bool stop;
  final ValueChanged<FocusMode> onMode;
  final VoidCallback onPlay, onSong, onLook, onTimer, onClose;
  final ValueChanged<bool> onBlock;

  double get _h => big ? 64 : 52;

  static final _pill = Colors.white.withValues(alpha: 0.12);
  static const _dark = Color(0xFF080A18);

  Widget _round(String tip, VoidCallback onTap, Widget child) => IconButton(
    tooltip: tip,
    onPressed: onTap,
    style: IconButton.styleFrom(
      fixedSize: Size.square(_h),
      backgroundColor: _pill,
      foregroundColor: Colors.white,
      shape: const CircleBorder(),
    ),
    icon: child,
  );

  Widget _modes(TextStyle style, {required bool fill}) => Container(
    decoration: BoxDecoration(
      color: _pill,
      borderRadius: BorderRadius.circular(_h / 2 + 4),
    ),
    padding: const EdgeInsets.all(2),
    child: Row(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (final m in FocusMode.values)
          Flexible(
            flex: fill ? 1 : 0,
            fit: fill ? FlexFit.tight : FlexFit.loose,
            child: Semantics(
              button: true,
              selected: mode == m,
              child: Material(
                color: mode == m ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(_h / 2),
                child: InkWell(
                  borderRadius: BorderRadius.circular(_h / 2),
                  onTap: () => onMode(m),
                  child: Container(
                    height: _h - 4,
                    alignment: fill ? Alignment.center : null,
                    padding: EdgeInsets.symmetric(
                      horizontal: fill
                          ? 4
                          : big
                          ? 26
                          : 14,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          m.label,
                          style: style.copyWith(
                            color: mode == m ? _dark : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _sound(TextStyle style, {required bool fill}) {
    final name = Text(
      custom ? 'My song' : mode.trackName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return Container(
      height: _h,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: _pill,
        borderRadius: BorderRadius.circular(_h / 2),
      ),
      child: Row(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          IconButton(
            tooltip: playing ? 'Pause music' : 'Play music',
            onPressed: onPlay,
            style: IconButton.styleFrom(
              fixedSize: Size.square(_h - 4),
              backgroundColor: Colors.white,
              foregroundColor: _dark,
              shape: const CircleBorder(),
            ),
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
          ),
          if (big) ...[
            const SizedBox(width: 10),
            _Bars(playing: playing, color: look.accent),
          ],
          SizedBox(width: big ? 10 : 6),
          if (fill) Expanded(child: name) else name,
          IconButton(
            tooltip: custom ? 'Use the built-in track' : 'Choose my own song',
            onPressed: onSong,
            style: IconButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
            ),
            icon: Icon(
              custom ? Icons.restart_alt : Icons.library_music_outlined,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  /// The switch as a round button, where a line is short.
  Widget _blockIcon() => IconButton(
    tooltip: blocking ? 'Stop blocking apps' : 'Block apps',
    isSelected: blocking,
    onPressed: () => onBlock(!blocking),
    style: IconButton.styleFrom(
      fixedSize: Size.square(_h),
      backgroundColor: blocking ? look.accent : _pill,
      foregroundColor: blocking ? _dark : Colors.white,
      shape: const CircleBorder(),
    ),
    icon: const Icon(Icons.app_blocking_outlined, size: 24),
  );

  Widget _block(TextStyle style, {required bool fill}) {
    final text = Text(
      'Block apps',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(_h / 2),
        onTap: () => onBlock(!blocking),
        child: Container(
          height: _h,
          padding: EdgeInsets.only(left: big ? 18 : 14, right: big ? 12 : 6),
          decoration: BoxDecoration(
            color: _pill,
            borderRadius: BorderRadius.circular(_h / 2),
          ),
          child: Row(
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (fill) Expanded(child: text) else text,
              SizedBox(width: big ? 12 : 4),
              Switch(
                value: blocking,
                onChanged: onBlock,
                activeThumbColor: look.base,
                activeTrackColor: look.accent,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.25),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: big ? 18 : 15,
      fontWeight: FontWeight.w500,
      color: Colors.white,
    );
    final close = _round(
      'Leave focus mode',
      onClose,
      const Icon(Icons.close, size: 24),
    );
    // Shows the colours it changes to.
    final swap = _round(
      black ? 'Use the app colours' : 'Use black',
      onLook,
      Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          gradient: LinearGradient(
            stops: const [0.5, 0.5],
            colors: black
                ? [
                    FlipLook.theme(
                      Theme.of(context).colorScheme.primary,
                      doneColor,
                    ).top,
                    doneColor,
                  ]
                : [FlipLook.black.base, FlipLook.black.ink],
          ),
        ),
      ),
    );
    final start = timerLabel == null
        ? null
        : FilledButton(
            onPressed: onTimer,
            style: FilledButton.styleFrom(
              backgroundColor: stop ? Colors.white : look.accent,
              foregroundColor: _dark,
              minimumSize: Size(0, _h),
              padding: EdgeInsets.symmetric(horizontal: big ? 34 : 20),
              shape: const StadiumBorder(),
            ),
            child: Text(
              timerLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: big ? 20 : 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
    final music = mode.asset != null;
    final gap = big ? 14.0 : 8.0;

    if (row) {
      // Scrolls sideways when the screen is too narrow for one line.
      return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  spacing: gap,
                  children: [
                    close,
                    swap,
                    _modes(style, fill: false),
                    if (music) _sound(style, fill: false),
                  ],
                ),
                SizedBox(width: gap),
                Row(
                  spacing: gap,
                  children: [
                    big ? _block(style, fill: false) : _blockIcon(),
                    ?start,
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            _modes(style, fill: true),
            LayoutBuilder(
              builder: (context, box) {
                // The name of the track gets the room that is left.
                final tight = music && box.maxWidth >= 350;
                return Row(
                  spacing: 8,
                  children: [
                    if (music) Expanded(child: _sound(style, fill: true)),
                    if (tight)
                      _block(style, fill: false)
                    else
                      Expanded(child: _block(style, fill: true)),
                  ],
                );
              },
            ),
            Row(
              spacing: 8,
              children: [
                close,
                swap,
                if (start != null) Expanded(child: start),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Four little bars that move while music plays.
class _Bars extends StatefulWidget {
  const _Bars({required this.playing, required this.color});

  final bool playing;
  final Color color;

  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> with SingleTickerProviderStateMixin {
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Bars old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final move = widget.playing && !MediaQuery.disableAnimationsOf(context);
    if (move == _beat.isAnimating) return;
    move ? _beat.repeat() : _beat.stop();
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _beat,
      builder: (context, _) => Row(
        spacing: 3,
        children: [
          for (final (height, speed) in [(10, 2), (18, 3), (13, 2), (16, 3)])
            Container(
              width: 3,
              height:
                  height *
                  (0.68 +
                      0.32 *
                          math.cos(2 * math.pi * _beat.value * speed + height)),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    ),
  );
}
