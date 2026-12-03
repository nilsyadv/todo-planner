import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/undo_popup.dart';
import '../domain/note.dart';
import 'note_providers.dart';
import 'notes_screen.dart' show noteColors;

/// Write or edit one note. Saves by itself when you leave (and when the app
/// goes to the background); a new note that is still empty is not kept.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId});

  /// Null = a new note.
  final String? noteId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen>
    with WidgetsBindingObserver {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late final NoteRepository _repo;
  String? _id;
  int? _color;
  bool _pinned = false;
  bool _loaded = false;
  bool _deleted = false;
  DateTime? _edited;

  @override
  void initState() {
    super.initState();
    // Captured here: providers must not be read in dispose.
    _repo = ref.read(noteRepositoryProvider);
    _id = widget.noteId;
    WidgetsBinding.instance.addObserver(this);
    if (_id == null) {
      _loaded = true;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final note = await _repo.getNote(_id!);
    if (!mounted) return;
    setState(() {
      if (note != null) {
        _title.text = note.title;
        _body.text = note.body;
        _color = note.colorValue;
        _pinned = note.isPinned;
        _edited = note.updatedAt;
      }
      _loaded = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _save();
  }

  bool get _isEmpty => _title.text.trim().isEmpty && _body.text.trim().isEmpty;

  Future<void> _save() async {
    if (_deleted || !_loaded) return;
    final id = _id;
    if (id == null) {
      if (_isEmpty) return;
      _id = await _repo.createNote(
        title: _title.text,
        body: _body.text,
        colorValue: _color,
        isPinned: _pinned,
      );
    } else {
      await _repo.updateNote(
        id,
        title: _title.text,
        body: _body.text,
        colorValue: _color,
        clearColor: _color == null,
        isPinned: _pinned,
      );
    }
    if (mounted) setState(() => _edited = DateTime.now());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Last chance (e.g. the route was replaced): fire and forget.
    if (!_deleted && _loaded && !(_id == null && _isEmpty)) {
      final id = _id;
      if (id == null) {
        _repo.createNote(
          title: _title.text,
          body: _body.text,
          colorValue: _color,
          isPinned: _pinned,
        );
      } else {
        _repo.updateNote(
          id,
          title: _title.text,
          body: _body.text,
          colorValue: _color,
          clearColor: _color == null,
          isPinned: _pinned,
        );
      }
    }
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    // Nothing saved yet and nothing typed: just leave.
    if (_id != null || !_isEmpty) {
      final sure = await confirmDelete(
        context,
        title: 'Delete this note?',
        message: 'You can undo it right after.',
      );
      if (!sure || !mounted) return;
    }
    final id = _id;
    _deleted = true;
    final overlay = Navigator.of(context, rootNavigator: true).context;
    if (id != null) await _repo.deleteNote(id);
    if (!mounted) return;
    context.pop();
    if (id != null && overlay.mounted) {
      showUndoPopup(
        overlay,
        message: 'Note deleted',
        onUndo: () => _repo.restoreNote(id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = [
      for (final w in '${_title.text} ${_body.text}'.trim().split(
        RegExp(r'\s+'),
      ))
        if (w.isNotEmpty) w,
    ].length;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.noteId == null ? 'New note' : 'Note'),
          actions: [
            IconButton(
              tooltip: _pinned ? 'Unpin' : 'Pin to top',
              icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
              onPressed: () => setState(() => _pinned = !_pinned),
            ),
            IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          ],
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _Swatch(
                          color: null,
                          selected: _color == null,
                          onTap: () => setState(() => _color = null),
                        ),
                        for (final c in noteColors)
                          _Swatch(
                            color: Color(c),
                            selected: _color == c,
                            onTap: () => setState(() => _color = c),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                      child: Column(
                        children: [
                          TextField(
                            controller: _title,
                            maxLines: null,
                            textCapitalization: TextCapitalization.sentences,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Title',
                              border: InputBorder.none,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _body,
                              maxLines: null,
                              expands: true,
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              textAlignVertical: TextAlignVertical.top,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Write something...',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _edited == null
                                ? 'Not saved yet'
                                : 'Edited ${DateFormat.MMMd().add_jm().format(_edited!)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Text(
                          words == 1 ? '1 word' : '$words words',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: color == null ? 'No color' : 'Note color',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(right: 10, top: 8, bottom: 8),
          decoration: BoxDecoration(
            color: color ?? Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: color == null
              ? Icon(Icons.format_color_reset, size: 16, color: scheme.outline)
              : (selected
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null),
        ),
      ),
    );
  }
}
