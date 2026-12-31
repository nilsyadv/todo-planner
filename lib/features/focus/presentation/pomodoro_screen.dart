import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../clock/data/focus_audio.dart';
import '../../clock/domain/focus_mode.dart';
import '../../focus_blocking/domain/focus_block.dart';
import '../../focus_blocking/presentation/focus_block_providers.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../home/presentation/home_cards.dart' show inkOnLime;
import '../../habits/domain/habit.dart' show dayKey;
import '../../shell/presentation/top_nav.dart';
import '../../tasks/domain/calendar.dart' show dateOnly, startOfWeek;
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_filter.dart' show compareTasks;
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart';
import '../domain/pomodoro.dart';
import 'focus_providers.dart';
import 'focus_widgets.dart';

/// Focus and break minutes to pick from.
const _presets = [(15, 3), (25, 5), (50, 10)];

/// Minutes of the break after [roundsPerSet] focus blocks.
const _longBreak = 15;

/// Focus blocks and breaks, optionally for one task. Finished blocks (and the
/// part of a block you ran before stopping, if it was at least a minute) are
/// kept as focus time on the task. The page stays alive in the shell, so the
/// timer keeps running while other pages are open.
class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key, this.taskId});

  final String? taskId;

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  late Pomodoro _timer;
  late final FocusRepository _repo; // read in initState: not in dispose
  late final FocusBlocker _blocker;
  late final ValueNotifier<({String left, bool focus})?> _run;
  late final FocusTimerLink _link;
  Timer? _ticker;
  String? _taskId;
  bool _awake = false;
  late final DateTime Function() _now;
  late final FocusAudio _audio;
  late final ValueNotifier<bool> _clockOpen;
  String? _playing;

  /// Day of the week whose timers are listed; null = today.
  int? _day;

  @override
  void initState() {
    super.initState();
    _now = ref.read(focusClockProvider);
    _audio = ref.read(pomodoroAudioProvider);
    _clockOpen = ref.read(focusClockOpenProvider);
    final settings =
        ref.read(appSettingsControllerProvider).value ?? const AppSettings();
    _timer = _newTimer(settings);
    _run = ref.read(pomodoroRunProvider);
    _repo = ref.read(focusRepositoryProvider);
    _blocker = ref.read(focusBlockerProvider);
    _taskId = widget.taskId;
    _link = ref.read(focusTimerLinkProvider)
      ..timer = _timer
      ..taskId = _taskId
      ..start = _start
      ..stop = _reset
      ..skipBreak = _skipBreak;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Pomodoro _newTimer(AppSettings s) => Pomodoro(
    focusLength: Duration(minutes: s.focusMinutes),
    restLength: Duration(minutes: s.breakMinutes),
    now: _now,
  );

  /// Nothing started: lengths may still change.
  bool get _fresh =>
      !_timer.running &&
      _timer.phase == PomodoroPhase.focus &&
      _timer.remaining == _timer.focusLength;

  /// Tells the navigation and the focus clock what is running.
  void _publish() {
    _run.value = _timer.running
        ? (
            left: _clock(_timer.remaining),
            focus: _timer.phase == PomodoroPhase.focus,
          )
        : null;
    _link
      ..timer = _timer
      ..taskId = _taskId
      ..round = math.min(_rounds.length + 1, roundsPerSet)
      ..changed();
  }

  /// Another task was picked: the time so far belongs to the one before.
  @override
  void didUpdateWidget(PomodoroScreen old) {
    super.didUpdateWidget(old);
    if (widget.taskId == _taskId) return;
    _saveSoFar();
    _taskId = widget.taskId;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    // After this frame: the navigation may be going away with this page.
    final run = _run, link = _link;
    scheduleMicrotask(() {
      try {
        run.value = null;
        link
          ..timer = null
          ..start = null
          ..stop = null
          ..skipBreak = null
          ..changed();
      } catch (_) {} // already disposed
    });
    _keepAwake(false);
    unawaited(_blocker.end());
    if (_playing != null) unawaited(_audio.stop());
    // Log what was focused so far; nothing here reads a provider.
    _saveSoFar();
    super.dispose();
  }

  Future<void> _keepAwake(bool on) async {
    if (_awake == on) return;
    _awake = on;
    try {
      on ? await WakelockPlus.enable() : await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> _save(int seconds, DateTime? began, int planned) async {
    if (seconds < 1) return;
    await _repo.addSession(
      taskId: _taskId,
      startedAt: began ?? _now().subtract(Duration(seconds: seconds)),
      seconds: seconds,
      plannedSeconds: planned,
    );
  }

  /// Keeps the part of a block that was run, if it was at least a minute.
  void _saveSoFar() {
    final began = _timer.began;
    final seconds = _timer.takeFocusedSeconds();
    _timer.began = _timer.running && _timer.phase == PomodoroPhase.focus
        ? _now()
        : null;
    if (seconds < 60) return;
    unawaited(_save(seconds, began, _timer.focusLength.inSeconds));
  }

  List<FocusSession> get _week =>
      ref.read(focusWeekProvider(startOfWeek(ref.read(todayProvider)))).value ??
      const [];

  /// Finished blocks of this set of four.
  List<FocusSession> get _rounds {
    final set = currentRounds(_week, _now());
    return set.length == roundsPerSet && _timer.phase == PomodoroPhase.focus
        ? const []
        : set;
  }

  /// The chosen sound plays while a focus block runs, not over the music of
  /// the Focus clock.
  void _syncSound() {
    final sound = ref.read(appSettingsControllerProvider).value?.focusSound;
    final want =
        _timer.running &&
            _timer.phase == PomodoroPhase.focus &&
            !_clockOpen.value
        ? FocusMode.values.where((m) => m.name == sound).firstOrNull?.asset
        : null;
    if (want == _playing) return;
    _playing = want;
    unawaited(want == null ? _audio.stop() : _audio.play(want));
  }

  void _tick() {
    final began = _timer.began;
    if (_timer.phase == PomodoroPhase.focus) {
      final short =
          ref.read(appSettingsControllerProvider).value?.breakMinutes ?? 5;
      _timer.restLength = Duration(
        minutes: _rounds.length == roundsPerSet - 1
            ? math.max(_longBreak, short)
            : short,
      );
    }
    final event = _timer.tick();
    if (event is FocusFinished) {
      unawaited(_blocker.end()); // the break is free time
      _timer.began = null;
      // Another task may have had the first part: this one is finished.
      unawaited(_save(event.seconds, began, event.seconds));
      HapticFeedback.heavyImpact();
      if (mounted) showNoticePopup(context, 'Focus block done. Take a break.');
    } else if (event is RestFinished) {
      HapticFeedback.mediumImpact();
      if (mounted) {
        showNoticePopup(context, 'Break over. Ready for the next one?');
      }
    }
    _keepAwake(_timer.running);
    _syncSound();
    _publish();
    if (mounted) setState(() {});
  }

  void _start() {
    if (!_timer.running) _toggle();
  }

  void _skipBreak() => setState(() {
    _timer.skipRest();
    _publish();
  });

  void _toggle() {
    _timer.running ? _timer.pause() : _timer.start();
    _keepAwake(_timer.running);
    if (_timer.running && _timer.phase == PomodoroPhase.focus) {
      unawaited(_startBlocking());
    } else {
      unawaited(_blocker.end());
    }
    _syncSound();
    setState(_publish);
  }

  /// Covers the chosen apps until this focus block ends (when switched on in
  /// Settings > Focus blocking).
  Future<void> _startBlocking() async {
    final result = await _blocker.begin(
      BlockSource.pomodoro,
      until: _now().add(_timer.remaining),
    );
    if (!mounted) return;
    switch (result) {
      case BlockStart.needsPermission:
        showNoticePopup(
          context,
          'Focus blocking needs two permissions. Open Settings > Focus '
          'blocking.',
          duration: const Duration(seconds: 4),
        );
      case BlockStart.failed:
        showNoticePopup(context, 'Could not start focus blocking.');
      case BlockStart.started || BlockStart.notNeeded:
        break;
    }
    setState(() {});
  }

  void _reset() {
    unawaited(_blocker.end());
    _saveSoFar();
    _timer.reset();
    _keepAwake(false);
    _syncSound();
    setState(_publish);
  }

  static String _clock(Duration d) {
    final s = d.inSeconds + (d.inMilliseconds % 1000 > 0 ? 1 : 0);
    final m = s ~/ 60;
    return '${m.toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    // Lengths changed here or in Settings: a fresh timer takes them over.
    ref.listen(appSettingsControllerProvider, (_, next) {
      final s = next.value;
      if (s != null && _fresh) setState(() => _timer = _newTimer(s));
    });
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final width = MediaQuery.sizeOf(context).width / scale;
    final today = ref.watch(todayProvider);
    final sessions =
        ref.watch(focusWeekProvider(startOfWeek(today))).value ??
        const <FocusSession>[];
    final day = _day ?? today.weekday - 1;
    const gap = 14.0;
    final plan = _PlanCard(
      selected: _taskId,
      today: today,
      done: [
        for (final s in sessions)
          if (dateOnly(s.startedAt) == today) s,
      ],
    );
    final week = FocusWeekCard(
      sessions: sessions,
      day: day,
      onDay: (i) => setState(() => _day = i),
    );
    final timers = FocusDayCard(
      name: day == today.weekday - 1 ? 'Today' : weekdayNames[day],
      sessions: [
        for (final s in sessions)
          if (s.startedAt.weekday == day + 1) s,
      ],
      link: true,
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            MainPageHeader(
              left: const PageTitle('Pomodoro'),
              right: width >= 1100
                  ? Text(
                      DateFormat.MMMMEEEEd().format(today),
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: gap),
            _hero(context, width),
            const SizedBox(height: gap),
            if (width >= 1100)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 12, child: plan),
                    const SizedBox(width: gap),
                    Expanded(flex: 10, child: week),
                    const SizedBox(width: gap),
                    Expanded(flex: 11, child: timers),
                  ],
                ),
              )
            else if (width >= 700)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: plan),
                  const SizedBox(width: gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        week,
                        const SizedBox(height: gap),
                        timers,
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              plan,
              const SizedBox(height: gap),
              week,
              const SizedBox(height: gap),
              timers,
            ],
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, double width) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final soft = on.withValues(alpha: 0.80);
    final light = on.computeLuminance() > 0.5;
    final focus = _timer.phase == PomodoroPhase.focus;
    final accent = !light
        ? on
        : focus
        ? doneColor
        : upcomingColor;
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final tasks = ref.watch(allTasksProvider).value ?? const <Task>[];
    final task = tasks.where((x) => x.id == _taskId && !x.isDone).firstOrNull;
    final rounds = _rounds;
    final wide = width >= 900;
    final phone = width < 600;
    final now = _now();
    final ends = now.add(_timer.remaining);
    final clock = DateFormat.jm();
    final longNext = rounds.length == roundsPerSet - 1;
    final breakMinutes = longNext
        ? math.max(_longBreak, settings.breakMinutes)
        : settings.breakMinutes;

    final state = focus
        ? '${_timer.running ? 'Focusing, round' : 'Round'} '
              '${rounds.length + 1} of $roundsPerSet'
        : rounds.length == roundsPerSet
        ? 'Long break'
        : 'Break';
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final info = Column(
      crossAxisAlignment: align,
      children: [
        Text(
          state,
          style: t.textTheme.titleMedium?.copyWith(
            color: accent,
            fontWeight: FontWeight.w700,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            label: 'Time left',
            child: Text(
              _clock(_timer.remaining),
              style: t.textTheme.displayLarge?.copyWith(
                fontSize: phone ? 76 : 104,
                height: 1.1,
                letterSpacing: -2,
                color: on,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        Text(
          task?.title ?? 'No task chosen',
          maxLines: 2,
          textAlign: wide ? TextAlign.start : TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.titleLarge?.copyWith(
            color: on,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          focus
              ? 'Ends at ${clock.format(ends)}, then a $breakMinutes min break'
              : 'Next round at ${clock.format(ends)}',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: t.textTheme.bodyLarge?.copyWith(color: soft),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: light ? doneColor : on,
                foregroundColor: light ? inkOnLime : t.colorScheme.primary,
                minimumSize: const Size(150, 54),
              ),
              onPressed: _toggle,
              icon: Icon(_timer.running ? Icons.pause : Icons.play_arrow),
              label: Text(_timer.running ? 'Pause' : 'Start'),
            ),
            if (!_fresh && focus)
              _Quiet('Stop and save', color: on, onTap: _reset),
            if (!focus) _Quiet('Skip break', color: on, onTap: _skipBreak),
            if (!focus && task != null)
              _Quiet(
                'Task is done',
                color: on,
                onTap: () async {
                  await ref.read(taskRepositoryProvider).setDone(task.id, true);
                  if (context.mounted) context.go('/pomodoro');
                },
              ),
          ],
        ),
      ],
    );

    final dial = Semantics(
      label: 'Minutes left on a dial of 60 minutes',
      child: CustomPaint(
        size: Size.square(phone ? 210 : 260),
        painter: _DialPainter(
          minutes: _timer.remaining.inMilliseconds / 60000,
          color: accent,
          ink: on,
          center: t.colorScheme.primary,
        ),
      ),
    );

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: EdgeInsets.all(phone ? 20 : 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Row(
                children: [
                  dial,
                  const SizedBox(width: 36),
                  Expanded(child: info),
                  const SizedBox(width: 24),
                  SizedBox(width: 320, child: _controls(context, settings, on)),
                ],
              )
            else ...[
              Center(child: dial),
              const SizedBox(height: 12),
              info,
            ],
            const SizedBox(height: 18),
            _Rounds(
              done: rounds,
              phone: phone,
              current: focus ? _timer.began ?? now : ends,
              currentEnd: focus ? ends : ends.add(_timer.focusLength),
              progress: focus ? _timer.progress : 0,
              title: task?.title,
              focusLength: _timer.focusLength,
              rest: Duration(minutes: settings.breakMinutes),
              ink: on,
              accent: light ? doneColor : on,
              accentInk: light ? inkOnLime : t.colorScheme.primary,
            ),
            if (!wide) ...[
              const SizedBox(height: 18),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _controls(context, settings, on),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Length, app blocking and sound.
  Widget _controls(BuildContext context, AppSettings settings, Color on) {
    final t = Theme.of(context);
    final c = ref.read(appSettingsControllerProvider.notifier);
    final current = (settings.focusMinutes, settings.breakMinutes);
    final lengths = [..._presets, if (!_presets.contains(current)) current]
      ..sort((a, b) => a.$1.compareTo(b.$1));
    final label = t.textTheme.bodyLarge?.copyWith(color: on);
    final blocking =
        settings.focusBlocking &&
        settings.blockWithPomodoro &&
        settings.blockedApps.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Session length', style: label),
        const SizedBox(height: 8),
        _Choices(
          color: on,
          items: [
            for (final l in lengths)
              (
                label: '${l.$1} min',
                hint: '${l.$1} minutes focus, ${l.$2} minutes break',
                selected: l == current,
                // A block that was started keeps its length.
                onTap: _fresh
                    ? () async {
                        await c.setFocusMinutes(l.$1);
                        await c.setBreakMinutes(l.$2);
                      }
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/focus-blocking'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _blocker.running
                        ? 'Distracting apps are blocked'
                        : 'Block distracting apps',
                    style: label,
                  ),
                ),
              ),
            ),
            Semantics(
              label: 'Block distracting apps',
              child: Switch(
                value: blocking,
                activeThumbColor: Colors.white,
                activeTrackColor: upcomingColor,
                inactiveThumbColor: on.withValues(alpha: 0.80),
                inactiveTrackColor: on.withValues(alpha: 0.12),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                onChanged: (v) async {
                  if (v && settings.blockedApps.isEmpty) {
                    await context.push<void>('/focus-blocking');
                    return;
                  }
                  if (v) await c.setFocusBlocking(true);
                  await c.setBlockWithPomodoro(v);
                  if (!mounted) return;
                  if (!v) {
                    await _blocker.end();
                  } else if (_timer.running &&
                      _timer.phase == PomodoroPhase.focus) {
                    await _startBlocking();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Sound', style: label),
        const SizedBox(height: 8),
        _Choices(
          color: on,
          items: [
            for (final (id, name) in [
              ('', 'Off'),
              (FocusMode.study.name, 'Study'),
              (FocusMode.meditation.name, 'Calm'),
            ])
              (
                label: name,
                hint: 'Sound: $name',
                selected: settings.focusSound == id,
                onTap: () async {
                  await c.setFocusSound(id);
                  if (mounted) _syncSound();
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// A dial of 60 minutes: the slice is the time left.
class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.minutes,
    required this.color,
    required this.ink,
    required this.center,
  });

  final double minutes;
  final Color color, ink, center;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = ink.withValues(alpha: 0.07));
    const top = -math.pi / 2;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.79),
      top,
      minutes.clamp(0, 60) / 60 * 2 * math.pi,
      true,
      Paint()..color = color,
    );
    for (var i = 0; i < 60; i++) {
      final big = i % 5 == 0;
      final dir = Offset.fromDirection(top + i * math.pi / 30);
      canvas.drawLine(
        c + dir * r * (big ? 0.83 : 0.86),
        c + dir * r * (big ? 0.93 : 0.92),
        Paint()
          ..color = ink.withValues(alpha: big ? 1 : 0.45)
          ..strokeWidth = big ? 3.5 : 1.5,
      );
    }
    canvas.drawCircle(c, r * 0.10, Paint()..color = center);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.minutes != minutes || old.color != color || old.ink != ink;
}

/// The four rounds of a set: done, now and still to come, then a long break.
class _Rounds extends StatelessWidget {
  const _Rounds({
    required this.done,
    required this.phone,
    required this.current,
    required this.currentEnd,
    required this.progress,
    required this.title,
    required this.focusLength,
    required this.rest,
    required this.ink,
    required this.accent,
    required this.accentInk,
  });

  final List<FocusSession> done;
  final bool phone;

  /// Start and end of the round that runs or comes next.
  final DateTime current, currentEnd;
  final double progress;
  final String? title;
  final Duration focusLength, rest;
  final Color ink, accent, accentInk;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final clock = DateFormat.jm();
    // "9:25" is enough on a phone.
    final short = DateFormat('h:mm');
    String at(DateTime d) => (phone ? short : clock).format(d);
    final soft = ink.withValues(alpha: 0.80);

    final cards = <Widget>[];
    var end = currentEnd;
    for (var i = 0; i < roundsPerSet; i++) {
      final isDone = i < done.length;
      final isNow = i == done.length;
      var start = current;
      if (i > done.length) {
        start = end.add(rest);
        end = start.add(focusLength);
      }
      if (i > 0) {
        cards.add(
          Container(
            width: phone ? 6 : 14,
            height: 6,
            margin: EdgeInsets.symmetric(horizontal: phone ? 3 : 8),
            decoration: BoxDecoration(
              color: (i <= done.length ? accent : ink).withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );
      }
      final color = isDone ? accentInk : ink;
      cards.add(
        Expanded(
          child: Semantics(
            label:
                'Round ${i + 1}, ${clock.format(isDone ? done[i].startedAt : start)}'
                '${isDone ? ', done' : ''}',
            child: ExcludeSemantics(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: isDone ? accent : ink.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(16),
                ),
                foregroundDecoration: isNow
                    ? BoxDecoration(
                        border: Border.all(color: ink, width: 2),
                        borderRadius: BorderRadius.circular(16),
                      )
                    : null,
                child: Stack(
                  children: [
                    if (isNow && progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          color: accent,
                          backgroundColor: Colors.transparent,
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: phone ? 6 : 16,
                        vertical: phone ? 16 : 10,
                      ),
                      child: phone
                          ? Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  at(isDone ? done[i].startedAt : start),
                                  style: t.textTheme.titleSmall?.copyWith(
                                    color: color,
                                  ),
                                ),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        at(isDone ? done[i].startedAt : start),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.textTheme.titleSmall?.copyWith(
                                          color: color,
                                        ),
                                      ),
                                    ),
                                    if (isDone)
                                      Icon(Icons.check, size: 18, color: color),
                                  ],
                                ),
                                Text(
                                  isDone
                                      ? done[i].title ?? 'No task'
                                      : isNow
                                      ? title ?? 'No task chosen'
                                      : 'Up next',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.textTheme.bodySmall?.copyWith(
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final breakStyle = t.textTheme.bodySmall?.copyWith(color: soft);
    final all = done.length == roundsPerSet;
    return phone
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: cards),
              const SizedBox(height: 8),
              if (!all)
                Text('Long break at ${clock.format(end)}', style: breakStyle),
            ],
          )
        : Row(
            children: [
              ...cards,
              if (!all) ...[
                const SizedBox(width: 16),
                Text('Long break\n${clock.format(end)}', style: breakStyle),
              ],
            ],
          );
  }
}

/// Second button on the dark card.
class _Quiet extends StatelessWidget {
  const _Quiet(this.label, {required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: color.withValues(alpha: 0.12),
      foregroundColor: color,
      minimumSize: const Size(0, 54),
    ),
    onPressed: onTap,
    child: Text(label),
  );
}

typedef _Choice = ({
  String label,
  String hint,
  bool selected,
  VoidCallback? onTap,
});

/// A row of equal pills on the dark card; one is chosen.
class _Choices extends StatelessWidget {
  const _Choices({required this.color, required this.items});

  final Color color;
  final List<_Choice> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(
      children: [
        for (final (i, x) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: x.selected,
              enabled: x.onTap != null,
              label: x.hint,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: x.onTap == null && !x.selected ? 0.45 : 1,
                  child: Material(
                    color: x.selected ? color : color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: x.onTap,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            x.label,
                            style: t.textTheme.titleSmall?.copyWith(
                              color: x.selected ? t.colorScheme.primary : color,
                            ),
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
      ],
    );
  }
}

/// Today's tasks with the focus blocks planned and done for each. A tap picks
/// the task for the timer.
class _PlanCard extends ConsumerStatefulWidget {
  const _PlanCard({
    required this.selected,
    required this.today,
    required this.done,
  });

  final String? selected;
  final DateTime today;

  /// Today's sessions.
  final List<FocusSession> done;

  @override
  ConsumerState<_PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends ConsumerState<_PlanCard> {
  static const _short = 4, _most = 8;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final key = dayKey(widget.today);
    final plan = ref.watch(focusPlanProvider(key)).value ?? const {};
    final all = ref.watch(allTasksProvider).value ?? const <Task>[];
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final done = <String, int>{};
    for (final s in widget.done) {
      if (s.taskId == null || s.stoppedEarly) continue;
      done[s.taskId!] = (done[s.taskId!] ?? 0) + 1;
    }
    bool isToday(Task x) =>
        x.dueAt != null && dateOnly(x.dueAt!.toLocal()) == widget.today;
    final byId = {for (final x in all) x.id: x};
    final open = [
      for (final x in all)
        if (!x.isDone) x,
    ]..sort(compareTasks);
    final tasks = [
      for (final id in plan.keys) ?byId[id],
      for (final x in open)
        if (!plan.containsKey(x.id) &&
            (isToday(x) || x.id == widget.selected || done.containsKey(x.id)))
          x,
    ];
    final others = [
      for (final x in open)
        if (!tasks.contains(x)) x,
    ];
    // The chosen one stays visible.
    final shown = _all
        ? tasks
        : [
            ...tasks.take(_short),
            ...tasks.skip(_short).where((x) => x.id == widget.selected),
          ];
    final planned = [for (final id in plan.keys) ?byId[id]];
    final total = planned.fold<int>(0, (a, x) => a + plan[x.id]!);
    final reached = planned.fold<int>(
      0,
      (a, x) => a + math.min(plan[x.id]!, done[x.id] ?? 0),
    );
    void set(Task x, int n) =>
        unawaited(ref.read(focusRepositoryProvider).setPlan(x.id, key, n));

    return FocusPanel(
      title: 'Focus plan',
      trailing: Align(
        alignment: Alignment.centerRight,
        child: FocusNote(total == 0 ? '' : '$reached of $total sessions'),
      ),
      children: [
        if (tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: FocusNote(
              'No tasks for today. You can still start the timer.',
            ),
          ),
        for (final x in shown)
          _planRow(
            context,
            x,
            category: cats.where((c) => c.id == x.categoryId).firstOrNull?.name,
            plan: plan[x.id] ?? 0,
            done: done[x.id] ?? 0,
            muted: muted,
            onPlan: (n) => set(x, n),
          ),
        if (tasks.length > _short)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show less' : 'Show all ${tasks.length}'),
          ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () async {
            final picked = await _pickTask(context, others);
            if (picked == null) return;
            set(picked, 1);
            if (widget.selected == null && context.mounted) {
              context.go('/pomodoro?task=${picked.id}');
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Add a task to the plan'),
        ),
      ],
    );
  }

  Widget _planRow(
    BuildContext context,
    Task x, {
    required String? category,
    required int plan,
    required int done,
    required Color muted,
    required ValueChanged<int> onPlan,
  }) {
    final t = Theme.of(context);
    final on = x.id == widget.selected;
    final progress = x.isDone
        ? 'finished'
        : plan > 0
        ? '$done of $plan ${plan == 1 ? 'session' : 'sessions'}'
        : done > 0
        ? '$done done'
        : 'not planned';
    Widget button(IconData icon, String tip, int? n) => IconButton(
      tooltip: tip,
      style: IconButton.styleFrom(backgroundColor: Colors.transparent),
      onPressed: n == null ? null : () => onPlan(n),
      icon: Icon(icon, size: 20),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: on ? t.colorScheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                selected: on,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  // The address holds the choice; a second tap clears it.
                  onTap: x.isDone
                      ? null
                      : () => context.go(
                          on ? '/pomodoro' : '/pomodoro?task=${x.id}',
                        ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                x.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.textTheme.titleSmall?.copyWith(
                                  fontWeight: on ? FontWeight.w800 : null,
                                  decoration: x.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              Text(
                                [?category, progress].join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (plan > 0) ...[
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 74),
                            child: Wrap(
                              spacing: 5,
                              runSpacing: 5,
                              children: [
                                for (var i = 0; i < plan; i++)
                                  Container(
                                    width: 13,
                                    height: 13,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: i < done ? doneColor : null,
                                      border: Border.all(
                                        width: 2,
                                        color: i < done
                                            ? doneColor
                                            : muted.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (on && plan > 0)
              button(Icons.remove, 'One session less', plan - 1),
            if (!x.isDone)
              button(
                Icons.add,
                'Plan one more session',
                plan >= _most ? null : math.max(plan, done) + 1,
              ),
          ],
        ),
      ),
    );
  }

  Future<Task?> _pickTask(BuildContext context, List<Task> tasks) =>
      showPopup<Task>(
        context,
        builder: (popup) => Popup(
          title: 'Plan a session for',
          children: [
            if (tasks.isEmpty)
              const FocusNote('Every open task is on the plan already.'),
            for (final x in tasks)
              PopupRow(
                title: x.title,
                subtitle: x.dueAt == null
                    ? 'No date'
                    : DateFormat.MMMd().format(x.dueAt!.toLocal()),
                onTap: () => Navigator.of(popup).pop(x),
              ),
          ],
        ),
      );
}
