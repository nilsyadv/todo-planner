import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/widgets/draft_review.dart';
import '../domain/task_template.dart';

/// Pick a template, review its tasks, add what you want. Dates are counted
/// from today, so a template works any day. (A tab of the Categories &
/// templates page.)
class TemplatesView extends ConsumerStatefulWidget {
  const TemplatesView({super.key, required this.header, this.onOpenChanged});

  /// First thing in the list; hidden while a template is open.
  final Widget header;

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

  Future<void> _open(TaskTemplate template) async {
    final categories = await ref.read(categoriesProvider.future);
    if (!mounted) return;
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
    // Read when the user acts; a provider nobody watches never loads.
    ref.watch(categoriesProvider);
    final selected = _selected;
    if (selected == null) return _list(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Responsive.formWidth),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back to templates',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: close,
                  ),
                  Icon(selected.icon, color: Color(selected.color)),
                  const SizedBox(width: 8),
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
        ),
      ),
    );
  }

  String _query = '';

  bool _matches(TaskTemplate t) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return t.name.toLowerCase().contains(q) ||
        t.description.toLowerCase().contains(q) ||
        t.tasks.any((x) => x.title.toLowerCase().contains(q));
  }

  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [
      for (final t in builtInTemplates)
        if (_matches(t)) t,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final columns = Responsive.columns(
          box.maxWidth / scale,
          minTile: 340,
          max: 3,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            widget.header,
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                'Ready-made sets of tasks. You choose what to add and can '
                'edit everything first.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search templates',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No template matches "$_query".',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              TileRows(
                columns: columns,
                gap: 14,
                children: [
                  for (final x in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _TemplateCard(
                        key: ValueKey(x.id),
                        template: x,
                        onOpen: () => _open(x),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// A template as a card: icon and name, what it is for, the first tasks in it
/// and how many there are.
class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    super.key,
    required this.template,
    required this.onOpen,
  });

  final TaskTemplate template;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final color = harmonize(Color(template.color), t.colorScheme);

    return InnerCard(
      radius: 24,
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconBadge(template.icon, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            template.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${template.tasks.length} tasks',
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  template.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                for (final x in template.tasks.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(Icons.circle_outlined, size: 16, color: color),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            x.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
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
    );
  }
}
