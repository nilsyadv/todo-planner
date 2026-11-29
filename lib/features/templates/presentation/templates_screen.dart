import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/widgets/draft_review.dart';
import '../domain/task_template.dart';

/// Pick a template, review its tasks, add what you want. Dates are counted
/// from today, so a template works any day. (A tab of the Categories &
/// templates page.)
class TemplatesView extends ConsumerStatefulWidget {
  const TemplatesView({super.key, this.onOpenChanged});

  /// Told when a template opens or closes, so the page can handle Back.
  final ValueChanged<bool>? onOpenChanged;

  @override
  ConsumerState<TemplatesView> createState() => TemplatesViewState();
}

class TemplatesViewState extends ConsumerState<TemplatesView> {
  TaskTemplate? _selected;
  List<TaskDraft> _drafts = const [];

  bool get isOpen => _selected != null;

  void close() {
    setState(() => _selected = null);
    widget.onOpenChanged?.call(false);
  }

  void _open(TaskTemplate template) {
    final categories = ref.read(categoriesProvider).value ?? const <Category>[];
    setState(() {
      _selected = template;
      _drafts = templateToDrafts(
        template,
        categories,
        today: ref.read(todayProvider),
      );
    });
    widget.onOpenChanged?.call(true);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    if (selected == null) return _list(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back to templates',
                icon: const Icon(Icons.arrow_back),
                onPressed: close,
              ),
              Expanded(
                child: Text(
                  selected.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: DraftReview(
            key: ValueKey(selected.id),
            drafts: _drafts,
            summary: selected.description,
            hint:
                'Untick what you do not want, tap the pencil to edit. '
                'Dates count from today.',
            onBack: close,
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Start from a ready-made set of tasks. You choose what to add '
            'and can edit everything before it is created.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final t in builtInTemplates)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(t.icon, color: theme.colorScheme.onPrimaryContainer),
            ),
            title: Text(t.name),
            subtitle: Text('${t.description}\n${t.tasks.length} tasks'),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(t),
          ),
      ],
    );
  }
}
