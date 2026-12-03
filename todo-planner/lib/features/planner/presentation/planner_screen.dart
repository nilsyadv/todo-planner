import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../../core/providers/local_zone_provider.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../tasks/domain/task.dart';
import '../data/speech_input.dart';
import '../../tasks/presentation/widgets/draft_review.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../domain/plan_mapping.dart';
import '../domain/planner_exception.dart';
import '../domain/planner_settings.dart';
import '../domain/week_prompt.dart';
import 'planner_providers.dart';
import 'planner_settings_sheet.dart';

enum _Phase { input, loading, results }

/// Type or speak a goal, get suggested tasks, keep and edit the ones you like.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  final _text = TextEditingController();
  _Phase _phase = _Phase.input;
  PlannerException? _error;
  String? _summary;
  List<TaskDraft> _drafts = [];
  bool _listening = false;

  /// What was in the field when dictation started: speech is appended to it.
  String _textBeforeSpeech = '';

  // Held in a field: `ref` must not be used inside dispose(). Assigned in
  // initState, not lazily, or the first read would happen in dispose().
  late final SpeechInput _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechInputProvider);
  }

  @override
  void dispose() {
    // Fire and forget: the input may already be idle.
    _speech.stop();
    _text.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    showNoticePopup(context, message);
  }

  // ----------------------------------------------------------------- voice

  Future<void> _toggleListening() async {
    final speech = _speech;
    if (_listening) {
      await speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }

    _textBeforeSpeech = _text.text.trimRight();
    final ok = await speech.start(
      onText: (words, _) {
        if (!mounted) return;
        final prefix = _textBeforeSpeech.isEmpty ? '' : '$_textBeforeSpeech ';
        final joined = '$prefix$words';
        _text.value = TextEditingValue(
          text: joined.length > 2000 ? joined.substring(0, 2000) : joined,
          selection: TextSelection.collapsed(
            offset: joined.length > 2000 ? 2000 : joined.length,
          ),
        );
        setState(() {});
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ok) {
      _toast(
        'Voice input is not available. Check the microphone permission '
        'and that speech recognition is installed.',
      );
      return;
    }
    setState(() => _listening = true);
  }

  // ------------------------------------------------------------------ plan

  Future<bool> _ensureConsent(PlannerSettings settings) async {
    final consented = await ref.read(plannerConsentProvider.future);
    if (consented) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Send your goal to the AI?'),
        content: Text(
          'To make a plan, the app sends your goal, today\'s date, your time '
          'zone and your category names to your proxy server and to '
          '${settings.provider.label}, using your API key. '
          'Your existing tasks are not sent. Anything you speak is turned '
          'into text by your phone first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await ref.read(plannerConsentProvider.notifier).accept();
    return true;
  }

  Future<void> _openSettings() async {
    if (await showPlannerSettings(context) && mounted) {
      setState(() => _error = null);
    }
  }

  Future<void> _plan() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;

    final settings = await ref.read(plannerSettingsControllerProvider.future);
    if (!settings.isComplete) {
      await _openSettings();
      return;
    }
    if (!await _ensureConsent(settings)) return;

    if (_listening) {
      await _speech.stop();
    }
    if (!mounted) return;
    setState(() {
      _phase = _Phase.loading;
      _error = null;
      _listening = false;
    });

    try {
      final categories =
          ref.read(categoriesProvider).value ?? const <Category>[];
      final today = ref.read(todayProvider);
      final plan = await ref
          .read(plannerApiProvider)
          .plan(
            settings: settings,
            text: text,
            today: today,
            timezone: ref.read(localZoneProvider).id,
            categories: [for (final c in categories) c.name],
          );
      if (!mounted) return;
      setState(() {
        _summary = plan.summary;
        _drafts = planToDrafts(plan, categories, today: today);
        _phase = _Phase.results;
      });
    } on PlannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _phase = _Phase.input;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = PlannerException(
          PlannerErrorKind.server,
          'Something went wrong: $e',
        );
        _phase = _Phase.input;
      });
    }
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(plannerSettingsControllerProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI planner'),
        actions: [
          IconButton(
            tooltip: 'AI planner settings',
            icon: const Icon(Icons.tune),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: switch (_phase) {
          _Phase.input => _input(context, settings),
          _Phase.loading => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Planning...'),
              ],
            ),
          ),
          // A new plan is a new review: the key resets its ticks and edits.
          _Phase.results => DraftReview(
            key: ObjectKey(_drafts),
            drafts: _drafts,
            summary: _summary,
            onBack: () => setState(() => _phase = _Phase.input),
          ),
        },
      ),
    );
  }

  Widget _input(BuildContext context, PlannerSettings? settings) {
    final theme = Theme.of(context);
    final configured = settings?.isComplete ?? false;
    final error = _error;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (settings != null && !configured)
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: ListTile(
              leading: const Icon(Icons.key),
              title: const Text('Set up the AI planner'),
              subtitle: const Text(
                'Choose a provider and add your own API key and proxy address.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openSettings,
            ),
          ),
        Text(
          'What do you want to get done?',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_view_week, size: 18),
            label: const Text('Plan my week'),
            onPressed: () {
              // Your open tasks go into the box first, so you can see and
              // edit exactly what is sent.
              final tasks = ref.read(allTasksProvider).value ?? const [];
              setState(() {
                _text.text = buildWeekPlanPrompt(
                  tasks,
                  ref.read(todayProvider),
                );
              });
            },
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText:
                'e.g. Prepare for my maths exam on 15 December, '
                'about an hour a day, more on weekends',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: _listening ? 'Stop listening' : 'Speak your goal',
              icon: Icon(_listening ? Icons.mic : Icons.mic_none),
              onPressed: _toggleListening,
            ),
            if (_listening)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text('Listening...', style: theme.textTheme.bodyMedium),
              ),
            const Spacer(),
            FilledButton.icon(
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Plan'),
              onPressed: _text.text.trim().isEmpty ? null : _plan,
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 16),
          _ErrorCard(
            error: error,
            onSettings: error.needsSettings ? _openSettings : null,
          ),
        ],
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, this.onSettings});

  final PlannerException error;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  error.message,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],
          ),
          if (onSettings != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onSettings,
                child: const Text('Open settings'),
              ),
            ),
        ],
      ),
    );
  }
}
