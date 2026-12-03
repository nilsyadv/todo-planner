import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/planner_settings.dart';
import 'planner_providers.dart';

/// Provider, model, the user's own API key and the proxy address.
/// Returns true if the user saved.
Future<bool> showPlannerSettings(BuildContext context) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const PlannerSettingsSheet(),
  );
  return saved ?? false;
}

class PlannerSettingsSheet extends ConsumerStatefulWidget {
  const PlannerSettingsSheet({super.key});

  @override
  ConsumerState<PlannerSettingsSheet> createState() =>
      _PlannerSettingsSheetState();
}

class _PlannerSettingsSheetState extends ConsumerState<PlannerSettingsSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _model;
  late final TextEditingController _key;
  late final TextEditingController _proxy;
  late final TextEditingController _token;
  late AiProvider _provider;
  bool _showKey = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _model = TextEditingController();
    _key = TextEditingController();
    _proxy = TextEditingController();
    _token = TextEditingController();
    _provider = AiProvider.anthropic;
    _load();
  }

  Future<void> _load() async {
    final s = await ref.read(plannerSettingsControllerProvider.future);
    if (!mounted) return;
    setState(() {
      _provider = s.provider;
      _model.text = s.model.isEmpty ? (s.provider.defaultModel ?? '') : s.model;
      _key.text = s.apiKey;
      _proxy.text = s.proxyUrl;
      _token.text = s.accessToken;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _model.dispose();
    _key.dispose();
    _proxy.dispose();
    _token.dispose();
    super.dispose();
  }

  void _changeProvider(AiProvider next) {
    setState(() {
      // Replace the model only if it is empty or still the old default.
      final current = _model.text.trim();
      if (current.isEmpty || current == _provider.defaultModel) {
        _model.text = next.defaultModel ?? '';
      }
      _provider = next;
    });
  }

  Future<void> _save({bool clearKey = false}) async {
    if (!clearKey && !(_form.currentState?.validate() ?? false)) return;
    final settings = PlannerSettings(
      provider: _provider,
      model: _model.text.trim(),
      proxyUrl: normalizeProxyUrl(_proxy.text),
      accessToken: _token.text.trim(),
      apiKey: clearKey ? '' : _key.text.trim(),
    );
    await ref.read(plannerSettingsControllerProvider.notifier).save(settings);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;

    if (!_loaded) {
      return const SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + inset),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('AI planner settings', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'You bring your own AI key. It is stored encrypted on this '
                'phone and sent, with your goal, to the proxy address below '
                'for each plan. Use a proxy you run or trust.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<AiProvider>(
                isExpanded: true,
                initialValue: _provider,
                decoration: const InputDecoration(labelText: 'AI provider'),
                items: [
                  for (final p in AiProvider.values)
                    DropdownMenuItem(
                      value: p,
                      child: Text(p.label, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (p) {
                  if (p != null) _changeProvider(p);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _model,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Model',
                  hintText: _provider.modelHint,
                ),
                validator: (v) => validateModel(v ?? ''),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _key,
                obscureText: !_showKey,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'API key',
                  suffixIcon: IconButton(
                    tooltip: _showKey ? 'Hide key' : 'Show key',
                    icon: Icon(
                      _showKey ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _showKey = !_showKey),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').trim().length < 8 ? 'Paste your API key.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _proxy,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Proxy address',
                  hintText: 'https://planner.example.com',
                ),
                validator: (v) =>
                    validateProxyUrl(v ?? '', allowCleartext: kDebugMode),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _token,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Proxy access token (optional)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Save')),
              if (_key.text.isNotEmpty)
                TextButton(
                  onPressed: () => _save(clearKey: true),
                  child: const Text('Remove saved key'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
