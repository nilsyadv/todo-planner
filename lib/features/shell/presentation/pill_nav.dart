import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/glass.dart';
import '../../../core/widgets/pressable.dart';

/// Whether the dock slides away when it is not used. Tests turn it off.
final dockAutoHideProvider = Provider<bool>((ref) => true);

/// How long the dock stays out after the last touch.
final dockIdleProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 4),
);

/// The glass dock on the right edge, centred vertically. Today, Calendar and
/// Progress open the main tabs; Habits, Notes and Money open their own pages.
/// After a few idle seconds it slides off the screen and leaves a small grip;
/// tap or drag the grip to bring it back. The side bar holds everything else.
class PillNav extends ConsumerStatefulWidget {
  const PillNav({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<PillNav> createState() => _PillNavState();
}

class _PillNavState extends ConsumerState<PillNav> {
  bool _shown = true;
  Timer? _timer;
  int _lastIndex = 0;

  @override
  void initState() {
    super.initState();
    _lastIndex = widget.shell.currentIndex;
    _arm();
  }

  @override
  void didUpdateWidget(PillNav old) {
    super.didUpdateWidget(old);
    if (widget.shell.currentIndex != _lastIndex) {
      _lastIndex = widget.shell.currentIndex;
      _show();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    if (!ref.read(dockAutoHideProvider)) return;
    _timer = Timer(ref.read(dockIdleProvider), () {
      if (mounted) setState(() => _shown = false);
    });
  }

  void _show() {
    if (!_shown) setState(() => _shown = true);
    _arm();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shell = widget.shell;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    final itemW = (narrow ? 62.0 : 72.0) * (textScale > 1.3 ? 1.25 : 1.0);
    final itemH = 58.0 * (textScale > 1.3 ? 1.3 : 1.0);

    Widget item(String label, IconData icon, {int? branch, String? route}) {
      final on = branch != null && shell.currentIndex == branch;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: Pressable(
          scale: 0.92,
          child: Material(
            color: on ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () {
                _arm();
                if (branch != null) {
                  shell.goBranch(branch, initialLocation: on);
                } else if (route != null) {
                  context.push(route);
                }
              },
              child: SizedBox(
                width: itemW,
                height: itemH,
                child: ExcludeSemantics(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 21,
                        color: on ? scheme.onPrimary : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontWeight: on
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: on
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final items = [
      item('Today', CupertinoIcons.checkmark_circle, branch: 0),
      item('Calendar', CupertinoIcons.calendar, branch: 1),
      item('Progress', CupertinoIcons.chart_bar_alt_fill, branch: 2),
      item('Habits', CupertinoIcons.flame, route: '/habits'),
      item('Notes', CupertinoIcons.doc_text, route: '/notes'),
      item('Money', CupertinoIcons.creditcard, route: '/money'),
    ];

    final dock = Listener(
      onPointerDown: (_) => _arm(),
      child: GlassCard(
        radius: 32,
        padding: const EdgeInsets.all(6),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: size.height - 190),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 2),
                  items[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );

    final grip = Semantics(
      button: true,
      label: 'Show navigation',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _show,
        onHorizontalDragUpdate: (d) {
          if (d.delta.dx < 0) _show();
        },
        child: SizedBox(
          width: 28,
          height: 120,
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 8,
              height: 64,
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.32),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Align(
      alignment: Alignment.centerRight,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          AnimatedSlide(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            offset: _shown ? Offset.zero : const Offset(1.3, 0),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _shown ? 1 : 0,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IgnorePointer(ignoring: !_shown, child: dock),
              ),
            ),
          ),
          if (!_shown) grip,
        ],
      ),
    );
  }
}
