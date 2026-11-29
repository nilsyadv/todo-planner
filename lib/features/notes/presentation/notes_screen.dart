import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/wallpaper.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../domain/note.dart';
import 'note_providers.dart';

/// Colors a note can have (shown tinted over the theme's card color).
const noteColors = <int>[
  0xFFEF5350,
  0xFFFFA726,
  0xFFFFEE58,
  0xFF66BB6A,
  0xFF26C6DA,
  0xFF42A5F5,
  0xFFAB47BC,
  0xFFEC407A,
];

/// Notes: pinned first, searchable, two or three columns.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  bool _searching = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search notes',
            icon: Icon(_searching ? Icons.search_off : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _query = '';
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'New note',
        onPressed: () => context.push('/notes/new'),
        child: const Icon(Icons.edit_note),
      ),
      body: Column(
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search notes',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
          Expanded(
            child: notes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Something went wrong: $e')),
              data: (all) {
                final list = [
                  for (final n in all)
                    if (n.matches(_query)) n,
                ];
                if (list.isEmpty) {
                  return _Empty(searching: _query.isNotEmpty);
                }
                return _Grid(notes: list);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.searching});

  final bool searching;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              searching ? Icons.search_off : Icons.sticky_note_2_outlined,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              searching ? 'No matching notes' : 'No notes yet',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              searching
                  ? 'Try another word.'
                  : 'Tap the pencil to write your first note.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.notes});

  final List<Note> notes;

  @override
  Widget build(BuildContext context) {
    final pinned = [
      for (final n in notes)
        if (n.isPinned) n,
    ];
    final others = [
      for (final n in notes)
        if (!n.isPinned) n,
    ];

    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 900 ? 3 : (box.maxWidth >= 360 ? 2 : 1);
        Widget masonry(List<Note> list, int offset) {
          final cols = List.generate(columns, (_) => <Widget>[]);
          for (var i = 0; i < list.length; i++) {
            cols[i % columns].add(
              FadeSlideIn(
                index: offset + i,
                key: ValueKey(list[i].id),
                child: _NoteCard(note: list[i]),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in cols) Expanded(child: Column(children: c)),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            if (pinned.isNotEmpty) ...[label('Pinned'), masonry(pinned, 0)],
            if (pinned.isNotEmpty && others.isNotEmpty) label('Others'),
            if (others.isNotEmpty) masonry(others, pinned.length),
          ],
        );
      },
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final base = cardSurface(context);
    final color = note.colorValue == null
        ? base
        : Color.alphaBlend(
            Color(note.colorValue!).withValues(alpha: 0.30),
            base,
          );
    final preview = note.preview;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: color,
        shape: cardShape(context, radius: 18),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/notes/${note.id}'),
          onLongPress: () => showNoteActions(context, ref, note),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        note.heading.isEmpty ? 'Empty note' : note.heading,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (note.isPinned)
                      Icon(
                        Icons.push_pin,
                        size: 16,
                        color: theme.colorScheme.primary,
                        semanticLabel: 'Pinned',
                      ),
                  ],
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    preview,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Long-press popup for a note: pin, open, delete.
Future<void> showNoteActions(BuildContext context, WidgetRef ref, Note note) {
  final repo = ref.read(noteRepositoryProvider);
  final scheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              note.heading.isEmpty ? 'Empty note' : note.heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
          ),
          ListTile(
            leading: Icon(
              note.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
            ),
            title: Text(note.isPinned ? 'Unpin' : 'Pin to top'),
            onTap: () {
              Navigator.pop(sheet);
              repo.setPinned(note.id, !note.isPinned);
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Open'),
            onTap: () {
              Navigator.pop(sheet);
              context.push('/notes/${note.id}');
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: scheme.error),
            title: Text('Delete', style: TextStyle(color: scheme.error)),
            onTap: () async {
              Navigator.pop(sheet);
              final sure = await confirmDelete(
                context,
                title: 'Delete this note?',
                message: 'You can undo it right after.',
              );
              if (!sure) return;
              await repo.deleteNote(note.id);
              if (!context.mounted) return;
              showUndoPopup(
                context,
                message: 'Note deleted',
                onUndo: () => repo.restoreNote(note.id),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
