import 'package:material_ui/material_ui.dart';

/// One place for "how wide is this screen": grids pick their column count from
/// the width they are given.
class Responsive {
  const Responsive._();

  /// Widest a form-like page gets (settings, editors): it is centered.
  static const formWidth = 720.0;

  /// From this width the home page shows the list and the open task side by
  /// side (tablets, landscape).
  static const twoPaneWidth = 900.0;

  static bool isTwoPane(double width) => width >= twoPaneWidth;

  /// Columns for tiles that want at least [minTile] dp each.
  static int columns(double width, {double minTile = 420, int max = 4}) =>
      (width / minTile).floor().clamp(1, max);
}

/// Lays [children] out in rows of [columns] with equal-height cells. Works
/// inside a scroll view (unlike GridView it does not need a fixed height).
class TileRows extends StatelessWidget {
  const TileRows({
    super.key,
    required this.columns,
    required this.children,
    this.gap = 0,
  });

  final int columns;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) return Column(children: children);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) SizedBox(width: gap),
                Expanded(
                  child: i + c < children.length
                      ? children[i + c]
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}
