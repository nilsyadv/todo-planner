import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A short message in the centre of the screen with a Done button. It closes
/// by itself after [duration]. Use it instead of a snack bar for "saved",
/// "copied" and the like, so every message looks and behaves the same.
Future<void> showNoticePopup(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 2),
}) => showUndoPopup(
  context,
  message: message,
  onUndo: null,
  duration: duration,
);

/// The result of an action ("Task deleted") as a confirmation-style dialog:
/// an icon, the message, and Undo and Done buttons. It looks like the dialog
/// that asked "Delete this task?" (see `confirmDelete`). It closes by itself
/// after [duration], or at once when Done or Undo is pressed. No progress bar.
Future<void> showUndoPopup(
  BuildContext context, {
  required String message,
  required VoidCallback? onUndo,
  Duration duration = const Duration(seconds: 2),
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _ResultDialog(message: message, onUndo: onUndo, duration: duration),
  );
}

class _ResultDialog extends StatefulWidget {
  const _ResultDialog({
    required this.message,
    required this.onUndo,
    required this.duration,
  });

  final String message;
  final VoidCallback? onUndo;
  final Duration duration;

  @override
  State<_ResultDialog> createState() => _ResultDialogState();
}

class _ResultDialogState extends State<_ResultDialog> {
  // Cancelled in dispose: nothing is left running if the page goes away first.
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      icon: Icon(Icons.check_circle_outline, color: scheme.primary, size: 32),
      title: Text(widget.message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (widget.onUndo != null)
          TextButton(
            onPressed: () {
              widget.onUndo!();
              Navigator.of(context).pop();
            },
            child: const Text('Undo'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
