import '../../../../core/theme/harmonize.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/wallpaper.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../tasks/domain/task.dart';
import '../../../tasks/presentation/providers/task_providers.dart';
import '../../domain/category.dart';
import '../providers/category_providers.dart';

String _countText(int n) =>
    n == 0 ? 'No tasks' : (n == 1 ? '1 task' : '$n tasks');

/// The categories as cards: colour, name, how many tasks and how far along
/// they are (a tab of the Categories & templates page).
class CategoriesView extends ConsumerWidget {
  const CategoriesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider);
    // Tasks per category: all and done, so a card shows progress and what a
    // delete would be blocked by.
    final counts = <String, int>{};
    final done = <String, int>{};
    for (final t in ref.watch(allTasksProvider).value ?? const <Task>[]) {
      final id = t.categoryId;
      if (id == null) continue;
      counts[id] = (counts[id] ?? 0) + 1;
      if (t.isDone) done[id] = (done[id] ?? 0) + 1;
    }
    return categories.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Something went wrong: $e')),
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.label_outline,
                    size: 56,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(height: 12),
                  Text('No categories', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Categories group your tasks by colour.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => editCategory(context, ref, null),
                    icon: const Icon(Icons.add),
                    label: const Text('Add a category'),
                  ),
                ],
              ),
            ),
          );
        }
        final total = counts.values.fold<int>(0, (a, b) => a + b);
        return LayoutBuilder(
          builder: (context, box) {
            final columns = Responsive.columns(box.maxWidth, minTile: 320);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(
                    '${list.length} ${list.length == 1 ? 'category' : 'categories'}'
                    ' · ${total == 0 ? 'no tasks yet' : '$total tasks sorted'}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TileRows(
                  columns: columns,
                  gap: 12,
                  children: [
                    for (var i = 0; i < list.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: FadeSlideIn(
                          index: i,
                          key: ValueKey(list[i].id),
                          child: _CategoryCard(
                            category: list[i],
                            total: counts[list[i].id] ?? 0,
                            done: done[list[i].id] ?? 0,
                            onEdit: () => editCategory(context, ref, list[i]),
                            onDelete: () =>
                                _confirmDelete(context, ref, list[i]),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Category c,
  ) async {
    final repo = ref.read(categoryRepositoryProvider);
    final used = await repo.countTasks(c.id);
    if (!context.mounted) return;
    if (used > 0) {
      await _blocked(context, c, used);
      return;
    }
    final sure = await confirmDelete(
      context,
      title: 'Delete "${c.name}"?',
      message: 'This category has no tasks.',
    );
    if (!sure) return;
    try {
      await repo.deleteCategory(c.id);
    } on CategoryInUseException catch (e) {
      // A task was added in the meantime.
      if (context.mounted) await _blocked(context, c, e.taskCount);
    }
  }

  /// Tells why the category stays, and what to do about it.
  Future<void> _blocked(BuildContext context, Category c, int used) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        icon: Icon(Icons.block, color: scheme.error, size: 32),
        title: Text('Can\'t delete "${c.name}"', textAlign: TextAlign.center),
        content: Text(
          used == 1
              ? '1 task still uses this category. Move it to another '
                    'category or delete it first.'
              : '$used tasks still use this category. Move them to another '
                    'category or delete them first.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

/// Opens the add / edit dialog ([c] null = a new category).
Future<void> editCategory(
  BuildContext context,
  WidgetRef ref,
  Category? c,
) async {
  final result = await showDialog<({String name, int color})>(
    context: context,
    builder: (_) => _CategoryDialog(initial: c),
  );
  if (result == null) return;
  final repo = ref.read(categoryRepositoryProvider);
  if (c == null) {
    await repo.createCategory(result.name, result.color);
  } else {
    await repo.updateCategory(c.id, result.name, result.color);
  }
}

/// One category: a colour tile with its initial, the name, the count and a
/// progress bar in its own colour.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.total,
    required this.done,
    required this.onEdit,
    required this.onDelete,
  });

  final Category category;
  final int total;
  final int done;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = harmonize(Color(category.colorValue), scheme);
    final flat =
        theme.extension<WallpaperTheme>()?.motif == WallpaperMotif.plain;
    final initial = category.name.trim().isEmpty
        ? '?'
        : category.name.trim().characters.first.toUpperCase();

    return Pressable(
      scale: 0.98,
      child: Material(
        color: cardSurface(context),
        shape: cardShape(context, radius: 22),
        elevation: flat ? 0 : 5,
        shadowColor: color.withValues(alpha: 0.35),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: flat
                        ? null
                        : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              color,
                              HSLColor.fromColor(color)
                                  .withLightness(
                                    (HSLColor.fromColor(color).lightness - 0.12)
                                        .clamp(0.0, 1.0),
                                  )
                                  .toColor(),
                            ],
                          ),
                    color: flat ? color : null,
                  ),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _countText(total),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (total > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: done / total,
                            minHeight: 6,
                            color: color,
                            backgroundColor: color.withValues(alpha: 0.18),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$done of $total finished',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete ${category.name}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.initial});

  final Category? initial;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.name,
  );
  late int _color = widget.initial?.colorValue ?? categoryColors.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.initial == null ? 'New category' : 'Edit category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A live preview: how it will look as a card.
          Center(
            child: Chip(
              avatar: CircleAvatar(backgroundColor: Color(_color), radius: 8),
              label: Text(
                _name.text.trim().isEmpty ? 'Category name' : _name.text.trim(),
              ),
              side: BorderSide(color: Color(_color), width: 1.5),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Text('Colour', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in categoryColors)
                Semantics(
                  button: true,
                  selected: _color == c,
                  label: 'Colour',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == c
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: _color == c
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, (
                  name: _name.text.trim(),
                  color: _color,
                )),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
