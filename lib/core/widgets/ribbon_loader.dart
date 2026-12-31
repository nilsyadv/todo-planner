import 'package:material_ui/material_ui.dart';

/// The ribbon "P" of the app icon, unfolding and folding away again: the tail
/// first, then the bowl, then the stem. A still P when the phone asks for less
/// motion. Decorative: say what is happening in a text next to it.
class RibbonLoader extends StatefulWidget {
  const RibbonLoader({super.key, this.height = 160});

  final double height;

  @override
  State<RibbonLoader> createState() => _RibbonLoaderState();
}

class _RibbonLoaderState extends State<RibbonLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = RibbonPainter.unfolded;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(
          widget.height * RibbonPainter.box.width / RibbonPainter.box.height,
          widget.height,
        ),
        painter: RibbonPainter(_c),
      ),
    );
  }
}

/// One band of the ribbon: drawn along [path], cut at the folds by [clip].
/// Times are parts of one round: it grows from [inFrom] to [inTo] and is
/// pulled away from [outFrom] to [outTo].
class _Band {
  _Band(
    this.color,
    this.path,
    this.clip, {
    required this.inFrom,
    required this.inTo,
    required this.outFrom,
    required this.outTo,
    this.roundStart = false,
  });

  final Color color;
  final Path path;
  final Path clip;
  final double inFrom, inTo, outFrom, outTo;

  /// The free end of the ribbon is round, the folded ends are not.
  final bool roundStart;
}

class RibbonPainter extends CustomPainter {
  RibbonPainter(this.progress) : super(repaint: progress);

  /// 0..1, one round.
  final Animation<double> progress;

  /// A moment at which the whole P shows.
  static const unfolded = 0.52;

  /// The P in the coordinates of `design/app-icon` (1024 px).
  static const box = Rect.fromLTWH(275, 182, 474, 660);
  static const _width = 150.0;
  static const _curve = Cubic(0.45, 0, 0.3, 1);

  static final _bands = [
    // Stem (behind the others).
    _Band(
      const Color(0xFF00897C),
      Path()
        ..moveTo(350, 182)
        ..lineTo(350, 690),
      Path()
        ..moveTo(296, 203)
        ..lineTo(425, 332)
        ..lineTo(425, 720)
        ..lineTo(275, 720)
        ..lineTo(275, 252)
        ..arcToPoint(const Offset(296, 203), radius: const Radius.circular(70))
        ..close(),
      inFrom: 0.34,
      inTo: 0.46,
      outFrom: 0.86,
      outTo: 0.98,
    ),
    // Bowl.
    _Band(
      const Color(0xFF00C4B4),
      Path()
        ..moveTo(514, 577)
        ..arcToPoint(
          const Offset(514, 257),
          radius: const Radius.circular(160),
          clockwise: false,
        )
        ..lineTo(275, 257),
      Path()
        ..moveTo(345, 182)
        ..lineTo(1024, 182)
        ..lineTo(1024, 927)
        ..lineTo(514, 417)
        ..lineTo(425, 480)
        ..lineTo(425, 332)
        ..lineTo(296, 203)
        ..arcToPoint(const Offset(345, 182), radius: const Radius.circular(70))
        ..close(),
      inFrom: 0.14,
      inTo: 0.36,
      outFrom: 0.70,
      outTo: 0.88,
    ),
    // Tail.
    _Band(
      const Color(0xFF4BE87B),
      Path()
        ..moveTo(350, 767)
        ..lineTo(350, 697)
        ..arcToPoint(const Offset(470, 577), radius: const Radius.circular(120))
        ..lineTo(514, 577)
        ..arcToPoint(
          const Offset(674, 417),
          radius: const Radius.circular(160),
          clockwise: false,
        ),
      Path()
        ..moveTo(0, 417)
        ..lineTo(514, 417)
        ..lineTo(1024, 927)
        ..lineTo(1024, 1024)
        ..lineTo(0, 1024)
        ..close(),
      inFrom: 0,
      inTo: 0.16,
      outFrom: 0.58,
      outTo: 0.72,
      roundStart: true,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    canvas.scale(size.width / box.width, size.height / box.height);
    canvas.translate(-box.left, -box.top);
    for (final b in _bands) {
      final end = _curve.transform(
        ((t - b.inFrom) / (b.inTo - b.inFrom)).clamp(0.0, 1.0),
      );
      final start = _curve.transform(
        ((t - b.outFrom) / (b.outTo - b.outFrom)).clamp(0.0, 1.0),
      );
      if (end <= start) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..color = b.color;
      final metric = b.path.computeMetrics().first;
      canvas.save();
      canvas.clipPath(b.clip);
      canvas.drawPath(
        metric.extractPath(metric.length * start, metric.length * end),
        paint,
      );
      if (b.roundStart) {
        final at = metric.getTangentForOffset(metric.length * start)!.position;
        canvas.drawCircle(at, _width / 2, Paint()..color = b.color);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(RibbonPainter old) => old.progress != progress;
}
