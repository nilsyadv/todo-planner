import '../../../../core/widgets/popup.dart';
import '../../../../core/theme/harmonize.dart';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/soft_ui.dart';
import '../../../tasks/domain/task.dart';
import '../../../tasks/presentation/providers/task_providers.dart';
import '../../../tasks/presentation/widgets/week_time_grid.dart'
    show categoryIcon;
import '../../domain/category.dart';
import '../providers/category_providers.dart';

String _countText(int n) =>
    n == 0 ? 'No tasks' : (n == 1 ? '1 task' : '$n tasks');

/// The categories as cards: colour, name, how many tasks and how far along
/// they are (a tab of the Categories & templates page).
class CategoriesView extends ConsumerWidget {
  const CategoriesView({super.key, required this.header, this.action});

  final Widget header;

  /// Shown next to the count (wide screens).
  final Widget? action;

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
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final columns = Responsive.columns(
          box.maxWidth / scale,
          minTile: 340,
          max: 3,
        );
        final list = categories.value;
        final total = counts.values.fold<int>(0, (a, b) => a + b);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            header,
            if (categories.hasError)
              Text('Something went wrong: ${categories.error}')
            else if (list == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        list.isEmpty
                            ? 'No categories yet. They group your tasks by '
                                  'colour.'
                            : '${list.length} '
                                  '${list.length == 1 ? 'category' : 'categories'}, '
                                  '${total == 0 ? 'no tasks yet' : '$total tasks sorted'}. '
                                  'Tap one to see its tasks.',
                        style: muted,
                      ),
                    ),
                    ?action,
                  ],
                ),
              ),
              TileRows(
                columns: columns,
                gap: 14,
                children: [
                  for (final c in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _CategoryCard(
                        key: ValueKey(c.id),
                        category: c,
                        total: counts[c.id] ?? 0,
                        done: done[c.id] ?? 0,
                        onOpen: () => context.push('/search?category=${c.id}'),
                        onEdit: () => editCategory(context, ref, c),
                        onDelete: () => _confirmDelete(context, ref, c),
                      ),
                    ),
                ],
              ),
            ],
          ],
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
  Future<void> _blocked(BuildContext context, Category c, int used) =>
      tellPopup(
        context,
        icon: CupertinoIcons.tag,
        title: 'Can\'t delete "${c.name}"',
        message: used == 1
            ? '1 task still uses this category. Move it to another '
                  'category or delete it first.'
            : '$used tasks still use this category. Move them to another '
                  'category or delete them first.',
      );
}

/// Opens the add / edit dialog ([c] null = a new category).
Future<void> editCategory(
  BuildContext context,
  WidgetRef ref,
  Category? c,
) async {
  final result = await showPopup<({String name, int color})>(
    context,
    form: true,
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

/// One category: icon in its colour, name, count and how much is finished.
/// Tap to see its tasks.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    super.key,
    required this.category,
    required this.total,
    required this.done,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Category category;
  final int total;
  final int done;
  final VoidCallback onOpen, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final color = harmonize(Color(category.colorValue), t.colorScheme);
    final radius = BorderRadius.circular(24);
    final plain = IconButton.styleFrom(backgroundColor: Colors.transparent);

    return InnerCard(
      radius: 24,
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconBadge(categoryIcon(category.name), color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _countText(total),
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit ${category.name}',
                      style: plain,
                      icon: const Icon(CupertinoIcons.pencil, size: 20),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      tooltip: 'Delete ${category.name}',
                      style: plain,
                      icon: const Icon(CupertinoIcons.trash, size: 20),
                      onPressed: onDelete,
                    ),
                  ],
                ),
                if (total > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12, right: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: done / total,
                            minHeight: 8,
                            color: color,
                            backgroundColor: color.withValues(alpha: 0.18),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$done of $total finished',
                          style: t.textTheme.bodySmall?.copyWith(color: muted),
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
    final tile = Color(_color);
    return Popup(
      title: widget.initial == null ? 'New category' : 'Edit category',
      main: FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (
                name: _name.text.trim(),
                color: _color,
              )),
        child: const Text('Save category'),
      ),
      children: [
        Row(
          children: [
            // How it will look on its card.
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: tile,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                categoryIcon(_name.text),
                color:
                    ThemeData.estimateBrightnessForColor(tile) ==
                        Brightness.dark
                    ? Colors.white
                    : const Color(0xFF14182F),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: TextField(
                controller: _name,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const PopupLabel('Colour'),
        PopupSwatches(
          colors: categoryColors,
          selected: _color,
          onPick: (c) => setState(() => _color = c),
        ),
      ],
    );
  }
}
