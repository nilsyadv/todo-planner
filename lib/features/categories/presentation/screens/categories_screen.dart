import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../tasks/domain/task.dart';
import '../../../tasks/presentation/providers/task_providers.dart';
import '../../domain/category.dart';
import '../providers/category_providers.dart';

String _countText(int n) =>
    n == 0 ? 'No tasks' : (n == 1 ? '1 task' : '$n tasks');

/// The categories list (a tab of the Categories & templates page).
class CategoriesView extends ConsumerWidget {
  const CategoriesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    // Tasks per category, so the list shows what a delete would be blocked by.
    final counts = <String, int>{};
    for (final t in ref.watch(allTasksProvider).value ?? const <Task>[]) {
      final id = t.categoryId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return categories.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Something went wrong: $e')),
      data: (list) => list.isEmpty
          ? const Center(child: Text('No categories'))
          : ListView(
              children: [
                for (final c in list)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Color(c.colorValue),
                      radius: 12,
                    ),
                    title: Text(c.name),
                    subtitle: Text(_countText(counts[c.id] ?? 0)),
                    onTap: () => editCategory(context, ref, c),
                    trailing: IconButton(
                      tooltip: 'Delete ${c.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _confirmDelete(context, ref, c),
                    ),
                  ),
              ],
            ),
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
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in categoryColors)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _color = c),
                  child: CircleAvatar(
                    backgroundColor: Color(c),
                    radius: 16,
                    child: _color == c
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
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
