import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/widgets/undo_popup.dart';
import '../../focus_blocking/domain/focus_block.dart';
import '../../focus_blocking/presentation/focus_block_providers.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../domain/pomodoro.dart';
import 'focus_providers.dart';

/// Focus blocks and breaks, optionally for one task. Finished blocks (and the
/// part of a block you ran before stopping, if it was at least a minute) are
/// kept as focus time on the task.
class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key, this.taskId});

  final String? taskId;

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  late final Pomodoro _timer;
  late final FocusRepository _repo; // read in initState: not in dispose
  late final FocusBlocker _blocker;
  Timer? _ticker;
  String? _taskId;
  int _blocks = 0;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    final settings =
        ref.read(appSettingsControllerProvider).value ?? const AppSettings();
    _timer = Pomodoro(
      focusLength: Duration(minutes: settings.focusMinutes),
      restLength: Duration(minutes: settings.breakMinutes),
      now: DateTime.now,
    );
    _repo = ref.read(focusRepositoryProvider);
    _blocker = ref.read(focusBlockerProvider);
    _taskId = widget.taskId;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _keepAwake(false);
    unawaited(_blocker.end());
    // Log what was focused so far; nothing here reads a provider.
    unawaited(_save(_timer.takeFocusedSeconds(), minimum: 60));
    super.dispose();
  }

  Future<void> _keepAwake(bool on) async {
    if (_awake == on) return;
    _awake = on;
    try {
      on ? await WakelockPlus.enable() : await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> _save(int seconds, {int minimum = 1}) async {
    if (seconds < minimum) return;
    await _repo.addSession(
      taskId: _taskId,
      startedAt: DateTime.now().subtract(Duration(seconds: seconds)),
      seconds: seconds,
    );
  }

  void _tick() {
    final event = _timer.tick();
    if (event is FocusFinished) {
      _blocks++;
      unawaited(_blocker.end()); // the break is free time
      unawaited(_save(event.seconds));
      HapticFeedback.heavyImpact();
      if (mounted) showNoticePopup(context, 'Focus block done. Take a break.');
    } else if (event is RestFinished) {
      HapticFeedback.mediumImpact();
      if (mounted) {
        showNoticePopup(context, 'Break over. Ready for the next one?');
      }
    }
    _keepAwake(_timer.running);
    if (mounted) setState(() {});
  }

  void _toggle() {
    _timer.running ? _timer.pause() : _timer.start();
    _keepAwake(_timer.running);
    if (_timer.running && _timer.phase == PomodoroPhase.focus) {
      unawaited(_startBlocking());
    } else {
      unawaited(_blocker.end());
    }
    setState(() {});
  }

  /// Covers the chosen apps until this focus block ends (when switched on in
  /// Settings > Focus blocking).
  Future<void> _startBlocking() async {
    final result = await _blocker.begin(
      BlockSource.pomodoro,
      until: DateTime.now().add(_timer.remaining),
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
    unawaited(_save(_timer.takeFocusedSeconds(), minimum: 60));
    _timer.reset();
    _keepAwake(false);
    setState(() {});
  }

  static String _clock(Duration d) {
    final s = d.inSeconds + (d.inMilliseconds % 1000 > 0 ? 1 : 0);
    final m = s ~/ 60;
    return '${m.toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tasks = ref.watch(allTasksProvider).value ?? const [];
    final open = [
      for (final t in tasks)
        if (!t.isDone) t,
    ];
    final focus = _timer.phase == PomodoroPhase.focus;

    return Scaffold(
      appBar: AppBar(title: const Text('Pomodoro')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.taskId == null && open.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    initialValue: _taskId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Focus on',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No task'),
                      ),
                      for (final t in open)
                        DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _taskId = v),
                  )
                else if (_taskId != null)
                  Text(
                    tasks
                            .where((t) => t.id == _taskId)
                            .map((t) => t.title)
                            .firstOrNull ??
                        '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                const SizedBox(height: 24),
                Text(
                  focus ? 'Focus' : 'Break',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: focus ? scheme.primary : scheme.tertiary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: _timer.progress,
                          strokeWidth: 10,
                          backgroundColor: scheme.onSurface.withValues(
                            alpha: 0.1,
                          ),
                          color: focus ? scheme.primary : scheme.tertiary,
                        ),
                      ),
                      Semantics(
                        label: 'Time left',
                        child: Text(
                          _clock(_timer.remaining),
                          style: theme.textTheme.displayMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: _toggle,
                      icon: Icon(
                        _timer.running ? Icons.pause : Icons.play_arrow,
                      ),
                      label: Text(_timer.running ? 'Pause' : 'Start'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _reset,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset'),
                    ),
                    if (!focus)
                      TextButton(
                        onPressed: () {
                          _timer.skipRest();
                          setState(() {});
                        },
                        child: const Text('Skip break'),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_blocker.running)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.block, size: 16, color: scheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Distracting apps are blocked',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  _blocks == 0
                      ? 'Lengths are in Settings.'
                      : 'Blocks done this time: $_blocks',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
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
