import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A short message at the bottom of the screen ("saved", "copied"). The page
/// stays usable; it goes away by itself, or with a tap or a swipe down.
Future<void> showNoticePopup(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 3),
}) =>
    showUndoPopup(context, message: message, onUndo: null, duration: duration);

/// The result of an action ("Task deleted") with an Undo button, at the
/// bottom of the screen. The page stays usable and the message stays when the
/// page changes. Only one at a time: a new message replaces the old one.
///
/// Things are deleted without a question first, so this has to stay long
/// enough to read and to reach.
Future<void> showUndoPopup(
  BuildContext context, {
  required String message,
  required VoidCallback? onUndo,
  Duration duration = const Duration(seconds: 6),
}) async {
  final overlay = Navigator.of(context, rootNavigator: true).overlay;
  if (overlay == null) return;
  hideUndoPopup();
  // Somebody who uses a screen reader needs longer to get to the button.
  final slow = MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _MessageBar(
      message: message,
      onUndo: onUndo,
      duration: slow ? duration * 5 : duration,
      onClosed: () => _remove(entry),
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

OverlayEntry? _current;

/// Takes the message away at once, for example when another person signs in:
/// Undo would work on the data of the last one.
void hideUndoPopup() {
  final entry = _current;
  if (entry != null) _remove(entry);
}

void _remove(OverlayEntry entry) {
  // Replaced or removed before.
  if (!identical(entry, _current)) return;
  _current = null;
  entry
    ..remove()
    ..dispose();
}

class _MessageBar extends StatefulWidget {
  const _MessageBar({
    required this.message,
    required this.onUndo,
    required this.duration,
    required this.onClosed,
  });

  final String message;
  final VoidCallback? onUndo;
  final Duration duration;
  final VoidCallback onClosed;

  @override
  State<_MessageBar> createState() => _MessageBarState();
}

class _MessageBarState extends State<_MessageBar>
    with SingleTickerProviderStateMixin {
  // Cancelled in dispose: nothing is left running if the app goes away first.
  late final Timer _timer = Timer(widget.duration, _close);
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _timer;
    _in.forward();
  }

  @override
  void dispose() {
    _timer.cancel();
    _in.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _timer.cancel();
    await _in.reverse();
    if (mounted) widget.onClosed();
  }

  void _undo() {
    // A second tap while it slides away must not undo twice.
    if (_closing) return;
    widget.onUndo!();
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final media = MediaQuery.of(context);
    final dark = t.brightness == Brightness.dark;
    // Dark on a light page, and the accent on a dark one.
    final ground = scheme.primary;
    final ink = scheme.onPrimary;
    final bright = scheme.secondary.computeLuminance() > 0.5;
    final (button, buttonInk) = dark
        ? (scheme.onPrimary, scheme.primary)
        : bright
        ? (scheme.secondary, scheme.onSecondary)
        : (scheme.secondaryContainer, scheme.onSecondaryContainer);
    final undo = widget.onUndo;
    final curve = CurvedAnimation(parent: _in, curve: Curves.easeOutCubic);

    return Positioned(
      left: 0,
      right: 0,
      bottom: media.viewInsets.bottom,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          child: Center(
            heightFactor: 1,
            child: FadeTransition(
              opacity: curve,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(curve),
                child: Dismissible(
                  key: const ValueKey('message-bar'),
                  direction: DismissDirection.down,
                  onDismissed: (_) => widget.onClosed(),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Material(
                        color: ground,
                        elevation: 10,
                        shadowColor: Colors.black.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(30),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: undo == null ? _close : null,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 44,
                                    ),
                                    child: Align(
                                      widthFactor: 1,
                                      heightFactor: 1,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        widget.message,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.textTheme.bodyLarge?.copyWith(
                                          color: ink,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                if (undo != null)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      backgroundColor: button,
                                      foregroundColor: buttonInk,
                                      minimumSize: const Size(64, 44),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                    ),
                                    onPressed: _undo,
                                    child: const Text('Undo'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
