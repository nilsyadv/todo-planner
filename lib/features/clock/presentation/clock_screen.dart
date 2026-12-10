import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../focus_blocking/domain/focus_block.dart';
import '../../focus_blocking/presentation/focus_block_providers.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../../core/tenancy/tenant_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/focus_audio.dart';
import '../data/focus_song_store.dart';
import '../domain/focus_mode.dart';
import '../domain/upcoming.dart';
import 'focus_dial.dart';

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
/// on): thin digits inside a ring of 60 ticks that light up second by second,
/// over a soft glow, no boxes. Pick Study, Gym or Meditation for looping
/// music. Tap anywhere to show or hide the controls.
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
  String? _customSong; // path for the current mode, if the person chose one

  DateTime _read() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    // Captured here: reading providers in dispose is not allowed.
    _audio = ref.read(focusAudioProvider);
    _songs = ref.read(focusSongStoreProvider);
    _blocker = ref.read(focusBlockerProvider);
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
    // Study, gym and meditation are focus time: cover the chosen apps.
    // (Nothing happens unless it is switched on in Settings > Focus blocking.)
    if (mode == FocusMode.clock) {
      unawaited(_blocker.end());
    } else {
      unawaited(_blocker.begin(BlockSource.clock));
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
    unawaited(_keepAwake(false));
    unawaited(_audio.stop());
    unawaited(_blocker.end());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = ref.watch(upcomingProvider).value ?? const <DayEntry>[];
    final next = upcoming.where((e) => e.at.isAfter(_now)).firstOrNull;
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final scheme = Theme.of(context).colorScheme;

    // The clock is always dark: lift the theme colour so it glows on black.
    final hsl = HSLColor.fromColor(scheme.primary);
    final accent = _mode == FocusMode.clock
        ? hsl.withLightness(hsl.lightness.clamp(0.62, 0.78)).toColor()
        : _mode.color;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                // Keep the dial clear of the control rows when they show.
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: FocusDial(
                  now: _now,
                  use24: use24,
                  accent: accent,
                  modeLabel: _mode == FocusMode.clock
                      ? null
                      : _mode.label.toUpperCase(),
                  next: next == null
                      ? null
                      : _NextChip(entry: next, now: _now, fontSize: 14),
                ),
              ),
            ),
            // Controls fade in and out; they never block the clock.
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_controls,
                child: AnimatedOpacity(
                  opacity: _controls ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: _Controls(
                    mode: _mode,
                    playing: _playing,
                    onMode: _setMode,
                    onPlay: _togglePlay,
                    custom: _customSong != null,
                    onChoose: _chooseSong,
                    onBuiltIn: _useBuiltIn,
                    onClose: () => context.pop(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Next · Dentist · 2 h 15 min", one short line.
class _NextChip extends StatelessWidget {
  const _NextChip({
    required this.entry,
    required this.now,
    required this.fontSize,
  });

  final DayEntry entry;
  final DateTime now;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final left = TimeLeft.between(now, entry.at);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => context.push('/tasks/${entry.task.id}'),
      child: Semantics(
        label: 'Next: ${entry.task.title}, ${left.spoken} left',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.notifications_none,
                  size: fontSize * 1.2,
                  color: const Color(0xFF9E9E9E),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${entry.task.title} · ${left.spoken}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFFBDBDBD),
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.mode,
    required this.playing,
    required this.onMode,
    required this.onPlay,
    required this.onClose,
    required this.custom,
    required this.onChoose,
    required this.onBuiltIn,
  });

  final FocusMode mode;
  final bool playing;
  final ValueChanged<FocusMode> onMode;
  final VoidCallback onPlay;
  final VoidCallback onClose;
  final bool custom;
  final VoidCallback onChoose;
  final VoidCallback onBuiltIn;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Leave focus mode',
                  color: Colors.white70,
                  icon: const Icon(Icons.close),
                  onPressed: onClose,
                ),
                const Spacer(),
                if (mode.asset != null)
                  Flexible(
                    child: Text(
                      custom ? 'My song' : mode.trackName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
                if (mode.asset != null)
                  IconButton(
                    tooltip: 'Choose my own song',
                    color: Colors.white70,
                    icon: const Icon(Icons.library_music_outlined),
                    onPressed: onChoose,
                  ),
                if (mode.asset != null && custom)
                  IconButton(
                    tooltip: 'Use the built-in track',
                    color: Colors.white70,
                    icon: const Icon(Icons.restart_alt),
                    onPressed: onBuiltIn,
                  ),
                if (mode.asset != null)
                  IconButton(
                    tooltip: playing ? 'Pause music' : 'Play music',
                    color: Colors.white,
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      size: 36,
                    ),
                    onPressed: onPlay,
                  ),
              ],
            ),
            const Spacer(),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in FocusMode.values)
                  ChoiceChip(
                    avatar: Icon(m.icon, size: 18),
                    label: Text(m.label),
                    selected: mode == m,
                    onSelected: (_) => onMode(m),
                  ),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
