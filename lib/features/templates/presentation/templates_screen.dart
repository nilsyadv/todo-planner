import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/wallpaper.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/pressable.dart';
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
        final columns = Responsive.columns(box.maxWidth, minTile: 340, max: 3);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Text(
                'Start from a ready-made set of tasks. You choose what to add '
                'and can edit everything before it is created.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search templates',
                prefixIcon: Icon(Icons.search),
                isDense: true,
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
                gap: 12,
                children: [
                  for (var i = 0; i < shown.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FadeSlideIn(
                        index: i,
                        key: ValueKey(shown[i].id),
                        child: _TemplateCard(
                          template: shown[i],
                          onOpen: () => _open(shown[i]),
                        ),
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

/// A template as a card: a colour banner with its icon and name, what it is
/// for, a taste of the tasks inside and how many there are.
class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.onOpen});

  final TaskTemplate template;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = Color(template.color);
    final flat =
        theme.extension<WallpaperTheme>()?.motif == WallpaperMotif.plain;
    final hsl = HSLColor.fromColor(color);
    final deeper = hsl
        .withLightness((hsl.lightness - 0.14).clamp(0.0, 1.0))
        .toColor();
    final n = template.tasks.length;
    final preview = template.tasks.take(2).map((t) => t.title).toList();

    return Pressable(
      scale: 0.98,
      child: Material(
        color: cardSurface(context),
        shape: cardShape(context, radius: 24),
        elevation: flat ? 0 : 6,
        shadowColor: color.withValues(alpha: 0.35),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner.
              Container(
                height: 92,
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                decoration: BoxDecoration(
                  gradient: flat
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [color, deeper],
                        ),
                  color: flat ? color.withValues(alpha: 0.14) : null,
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -6,
                      bottom: -10,
                      child: Icon(
                        template.icon,
                        size: 78,
                        color: (flat ? color : Colors.white).withValues(
                          alpha: flat ? 0.35 : 0.28,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: flat ? scheme.onSurface : Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    for (final title in preview)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(Icons.circle, size: 7, color: color),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          '$n tasks',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Preview', style: theme.textTheme.labelLarge),
                            const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
