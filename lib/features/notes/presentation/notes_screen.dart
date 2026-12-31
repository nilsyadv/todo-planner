import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/handwriting.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../../core/widgets/popup.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../shell/presentation/top_nav.dart';
import '../../tasks/domain/task.dart' show TaskDraft;
import '../../tasks/presentation/providers/task_providers.dart';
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
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesProvider);
    final all = notes.value ?? const <Note>[];
    final list = [
      for (final n in all)
        if (n.matches(_query)) n,
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            MainPageHeader(
              left: const PageTitle('Notes'),
              right: PageAction(
                'New note',
                tooltip: 'New note',
                onPressed: () => context.push('/notes/new'),
              ),
            ),
            const SizedBox(height: 14),
            if (all.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search notes',
                      prefixIcon: Icon(CupertinoIcons.search),
                      isDense: true,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            if (notes.hasError)
              Text('Something went wrong: ${notes.error}')
            else if (!notes.hasValue)
              const Center(child: CircularProgressIndicator())
            else if (list.isEmpty)
              _Empty(searching: _query.isNotEmpty)
            else
              _Grid(notes: list),
          ],
        ),
      ),
    );
  }
}

/// Puts what a note is about on the "To plan" list of the calendar.
Future<void> noteToTask(BuildContext context, WidgetRef ref, Note note) async {
  final repo = ref.read(taskRepositoryProvider);
  final id = await repo.createTask(
    TaskDraft(
      title: note.heading,
      notes: note.preview.isEmpty ? null : note.preview,
    ),
  );
  if (!context.mounted) return;
  await showUndoPopup(
    context,
    message: 'Added as a task. Give it a day under Calendar, To plan.',
    onUndo: () => repo.deleteTask(id),
  );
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
              searching ? CupertinoIcons.search : CupertinoIcons.doc_text,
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
                  : 'Tap + to write your first note.',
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
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final columns = Responsive.columns(
          box.maxWidth / scale,
          minTile: 170,
        ).clamp(1, box.maxWidth >= 1200 ? 4 : (box.maxWidth >= 700 ? 3 : 2));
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
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, c) in cols.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: Column(children: c)),
              ],
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final preview = note.preview;
    final color = note.colorValue == null
        ? null
        : harmonize(Color(note.colorValue!), t.colorScheme);
    final radius = BorderRadius.circular(22);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InnerCard(
        padding: EdgeInsets.zero,
        child: Material(
          // The colour of the note as a soft tint of the whole card.
          color: color?.withValues(alpha: 0.14) ?? Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => context.push('/notes/${note.id}'),
            onLongPress: () => showNoteActions(context, ref, note),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          note.heading.isEmpty ? 'Empty note' : note.heading,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (note.isPinned)
                        Padding(
                          padding: const EdgeInsets.only(right: 8, top: 2),
                          child: Icon(
                            CupertinoIcons.pin_fill,
                            size: 16,
                            color: t.colorScheme.primary,
                            semanticLabel: 'Pinned',
                          ),
                        ),
                    ],
                  ),
                  if (preview.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      preview,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: handwriting(
                        t.textTheme.bodySmall?.copyWith(color: muted),
                        size: 19,
                      ),
                    ),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat.MMMd().format(note.updatedAt.toLocal()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Make a task of it',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.transparent,
                        ),
                        icon: Icon(
                          CupertinoIcons.checkmark_circle,
                          size: 20,
                          color: muted,
                        ),
                        onPressed: () => noteToTask(context, ref, note),
                      ),
                    ],
                  ),
                ],
              ),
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
  return showPopup<void>(
    context,
    builder: (popup) => Popup(
      title: note.heading.isEmpty ? 'Empty note' : note.heading,
      children: [
        PopupRow(
          icon: note.isPinned ? CupertinoIcons.pin_slash : CupertinoIcons.pin,
          title: note.isPinned ? 'Unpin' : 'Pin to top',
          onTap: () {
            Navigator.pop(popup);
            repo.setPinned(note.id, !note.isPinned);
          },
        ),
        PopupRow(
          icon: CupertinoIcons.checkmark_circle,
          title: 'Make a task of it',
          onTap: () {
            Navigator.pop(popup);
            noteToTask(context, ref, note);
          },
        ),
        PopupRow(
          icon: CupertinoIcons.pencil,
          title: 'Open',
          onTap: () {
            Navigator.pop(popup);
            context.push('/notes/${note.id}');
          },
        ),
        const Divider(height: 13),
        PopupRow(
          icon: CupertinoIcons.trash,
          title: 'Delete',
          danger: true,
          onTap: () async {
            Navigator.pop(popup);
            await repo.deleteNote(note.id);
            if (!context.mounted) return;
            showUndoPopup(
              context,
              message: 'Note deleted',
              onUndo: () => repo.restoreNote(note.id),
            );
          },
        ),
      ],
    ),
  );
}
