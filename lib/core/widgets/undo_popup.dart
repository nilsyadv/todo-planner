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

/// "Deleted" confirmation as a small popup with Undo and Done. It closes by
/// itself after [duration] (a thin bar shows the time left), or at once when
/// Done or Undo is pressed.
Future<void> showUndoPopup(
  BuildContext context, {
  required String message,
  required VoidCallback? onUndo,
  Duration duration = const Duration(seconds: 2),
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _UndoPopup(message: message, onUndo: onUndo, duration: duration),
  );
}

class _UndoPopup extends StatefulWidget {
  const _UndoPopup({
    required this.message,
    required this.onUndo,
    required this.duration,
  });

  final String message;
  final VoidCallback? onUndo;
  final Duration duration;

  @override
  State<_UndoPopup> createState() => _UndoPopupState();
}

class _UndoPopupState extends State<_UndoPopup>
    with SingleTickerProviderStateMixin {
  // A controller instead of a Timer: it is disposed with the popup, so
  // nothing is left running if the page goes away first.
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) {
            Navigator.of(context).pop();
          }
        })
        ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, color: scheme.primary, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.end,
                    children: [
                      if (widget.onUndo != null)
                        TextButton(
                          onPressed: () {
                            widget.onUndo!();
                            Navigator.of(context).pop();
                          },
                          child: const Text('Undo'),
                        ),
                      FilledButton.tonal(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Time left before it closes.
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(22),
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) =>
                  LinearProgressIndicator(value: 1 - _c.value, minHeight: 4),
            ),
          ),
        ],
      ),
    );
  }
}
