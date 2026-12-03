import 'package:material_ui/material_ui.dart';

class SubtaskItem {
  const SubtaskItem({
    required this.id,
    required this.title,
    required this.isDone,
  });

  final String id;
  final String title;
  final bool isDone;
}

/// Checklist editor. Stateless about data: the owner decides where items live
/// (a local list on create, the database on edit).
class SubtaskEditor extends StatefulWidget {
  const SubtaskEditor({
    super.key,
    required this.items,
    required this.onAdd,
    required this.onDelete,
    this.onToggle,
  });

  final List<SubtaskItem> items;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onDelete;

  /// Null hides the checkbox (create flow has nothing to tick yet).
  final void Function(String id, bool done)? onToggle;

  @override
  State<SubtaskEditor> createState() => _SubtaskEditorState();
}

class _SubtaskEditorState extends State<SubtaskEditor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onAdd(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Checklist', style: Theme.of(context).textTheme.titleSmall),
        for (final item in widget.items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: widget.onToggle == null
                ? const Icon(Icons.subdirectory_arrow_right, size: 20)
                : Checkbox(
                    value: item.isDone,
                    onChanged: (v) => widget.onToggle!(item.id, v ?? false),
                  ),
            title: Text(
              item.title,
              style: item.isDone
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null,
            ),
            trailing: IconButton(
              tooltip: 'Delete item',
              icon: const Icon(Icons.close),
              onPressed: () => widget.onDelete(item.id),
            ),
          ),
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'Add checklist item',
            isDense: true,
            suffixIcon: IconButton(
              tooltip: 'Add item',
              icon: const Icon(Icons.add),
              onPressed: _submit,
            ),
          ),
        ),
      ],
    );
  }
}
