import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/widgets/undo_popup.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/task.dart';
import '../../domain/task_filter.dart';
import '../providers/task_providers.dart';
import '../widgets/task_quick_actions.dart';
import '../widgets/task_tile.dart';

/// Finds any task: by a word in its title or notes, by category, with or
/// without a date. Without a word it lists what is still open.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.categoryId});

  /// Category chosen at the start (from the Categories page).
  final String? categoryId;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _query = '';
  late String? _category = widget.categoryId;

  Future<void> _toggle(Task task, bool done) async {
    final repo = ref.read(taskRepositoryProvider);
    final at = task.dueAt;
    if (!task.isRecurring || !done || at == null) {
      return repo.setDone(task.id, done);
    }
    // A repeating task finishes one turn and moves on to the next.
    await repo.completeOccurrence(task.id, at);
    if (!mounted) return;
    showUndoPopup(
      context,
      message: 'Done for ${DateFormat.MMMd().format(at)}',
      onUndo: () => repo.clearOccurrence(task.id, at),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final byId = {for (final c in categories) c.id: c};
    final tasks = ref.watch(allTasksProvider);
    final found = applyTaskFilter(
      tasks.value ?? const [],
      TaskFilter(
        query: _query,
        categoryId: _category,
        showCompleted: _query.trim().isNotEmpty || _category != null,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Search tasks')),
      body: LayoutBuilder(
        builder: (context, box) {
          final columns = Responsive.columns(box.maxWidth);
          final rows = (found.length / columns).ceil();
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            itemCount: rows + 1,
            itemBuilder: (context, i) {
              if (i > 0) {
                return Row(
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: 12),
                      Expanded(
                        child: (i - 1) * columns + c < found.length
                            ? _tile(found[(i - 1) * columns + c], byId)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    // Coming from a category the list is the point.
                    autofocus: widget.categoryId == null,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Title or notes',
                      prefixIcon: Icon(CupertinoIcons.search),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final c in categories)
                        FilterChip(
                          label: Text(c.name),
                          selected: _category == c.id,
                          onSelected: (on) =>
                              setState(() => _category = on ? c.id : null),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                    child: Text(
                      tasks.isLoading && !tasks.hasValue
                          ? 'Loading'
                          : found.isEmpty
                          ? (_query.trim().isEmpty && _category == null
                                ? 'No open tasks.'
                                : 'No matching tasks. Try another word or '
                                      'category.')
                          : '${found.length} '
                                '${_query.trim().isEmpty && _category == null ? 'open ' : ''}'
                                '${found.length == 1 ? 'task' : 'tasks'}',
                      style: t.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _tile(Task task, Map<String, Category> byId) => TaskTile(
    key: ValueKey(task.id),
    inset: 0,
    task: task,
    category: byId[task.categoryId],
    onTap: () => context.push('/tasks/${task.id}'),
    onLongPress: () => showTaskQuickActions(context, ref, task),
    onToggleDone: (done) => _toggle(task, done),
    onToggleStar: () =>
        ref.read(taskRepositoryProvider).setStarred(task.id, !task.isStarred),
  );
}
