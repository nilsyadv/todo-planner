// Draws the app icon (Apple / macOS style: continuous-corner squircle, soft
// gradient, a single bold glyph, gentle highlight) and writes the PNGs the
// launcher-icon generator uses. Run:  flutter test tool/gen_icon_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _top = Color(0xFF4A3A2E); // warm umber
const _bottom = Color(0xFF211A15); // deep charcoal-brown
/// macOS "squircle": a superellipse, smoother than a rounded rectangle.
Path _squircle(Rect r, {double n = 5}) {
  final path = Path();
  const steps = 360;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps * 2 * math.pi;
    final c = math.cos(t), s = math.sin(t);
    final x = r.center.dx + r.width / 2 * c.sign * math.pow(c.abs(), 2 / n);
    final y = r.center.dy + r.height / 2 * s.sign * math.pow(s.abs(), 2 / n);
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path..close();
}

/// The glyph: a progress ring (a day nearly complete) in sunrise colours with
/// a bold white check inside and a spark where the ring ends.
void _glyph(Canvas canvas, double size, {required bool onGradient}) {
  final c = Offset(size / 2, size / 2);
  final r = size * 0.255;
  final stroke = size * 0.105;
  // Faint full track.
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0x24FFFFFF),
  );
  // The progress arc: 300 degrees, starting at the top, round caps.
  const start = -math.pi / 2;
  const sweep = 2 * math.pi * 300 / 360;
  final glow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke * 1.5
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x55C49A5E)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.03);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(start);
  final local = Rect.fromCircle(center: Offset.zero, radius: r);
  canvas.drawArc(local, 0, sweep, false, glow);
  canvas.drawArc(
    local,
    0,
    sweep,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = ui.Gradient.sweep(
        Offset.zero,
        const [Color(0xFFE8C99A), Color(0xFFD7B27A), Color(0xFFC49A5E)],
        const [0.0, 0.55, 1.0],
        TileMode.clamp,
        -0.3,
        sweep + 0.3,
      ),
  );
  // The gradient wraps at the start, so paint that round cap by hand.
  canvas.drawCircle(
    Offset(r, 0),
    stroke / 2,
    Paint()..color = const Color(0xFFE8C99A),
  );
  canvas.restore();
  // The check.
  final w = r * 1.0;
  final check = Path()
    ..moveTo(c.dx - w * 0.5, c.dy + w * 0.02)
    ..lineTo(c.dx - w * 0.12, c.dy + w * 0.4)
    ..lineTo(c.dx + w * 0.56, c.dy - w * 0.38);
  canvas.drawPath(
    check.shift(Offset(0, size * 0.012)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0x55000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.014),
  );
  canvas.drawPath(
    check,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF6EBD9),
  );
  // A four-point spark where the ring stops (about 11 o'clock).
  final ang = start + sweep + math.pi / 6;
  final sp = c + Offset(math.cos(ang), math.sin(ang)) * r;
  final sr = size * 0.075;
  final star = Path();
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    final rad = i.isEven ? sr : sr * 0.28;
    final pt = sp + Offset(math.cos(a), math.sin(a)) * rad;
    i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
  }
  star.close();
  canvas.drawPath(star, Paint()..color = const Color(0xFFF3DDB4));
}

Future<void> _write(
  String path,
  int px,
  void Function(Canvas, double) draw,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  draw(canvas, px.toDouble());
  final image = await recorder.endRecording().toImage(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  test('draw the app icon', () async {
    // Full-bleed icon: the launcher/OS applies its own mask.
    await _write('assets/icon/icon.png', 1024, (c, s) {
      final rect = Offset.zero & Size(s, s);
      c.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(s * 0.2, 0),
            Offset(s * 0.8, s),
            [_top, _bottom],
          ),
      );
      // Glossy light from the top.
      c.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(Offset(s * 0.5, s * 0.35), s * 0.7, [
            const Color(0x40E8C99A),
            const Color(0x00E8C99A),
          ]),
      );
      _glyph(c, s, onGradient: true);
    });
    // Adaptive foreground: glyph only, inside the safe zone (66%).
    await _write('assets/icon/icon_foreground.png', 1024, (c, s) {
      c.save();
      c.translate(s * 0.14, s * 0.14);
      c.scale(0.72);
      _glyph(c, s, onGradient: false);
      c.restore();
    });
    // A preview of how it looks on a squircle, for eyeballing.
    await _write('assets/icon/preview.png', 1024, (c, s) {
      final r = Rect.fromLTWH(s * 0.06, s * 0.06, s * 0.88, s * 0.88);
      c.drawShadow(_squircle(r), const Color(0xFF000000), 18, true);
      c.save();
      c.clipPath(_squircle(r));
      c.translate(r.left, r.top);
      c.scale(0.88);
      c.drawRect(
        Offset.zero & Size(s, s),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(s * 0.2, 0),
            Offset(s * 0.8, s),
            [_top, _bottom],
          ),
      );
      c.drawRect(
        Offset.zero & Size(s, s),
        Paint()
          ..shader = ui.Gradient.radial(Offset(s * 0.5, s * 0.35), s * 0.7, [
            const Color(0x40E8C99A),
            const Color(0x00E8C99A),
          ]),
      );
      _glyph(c, s, onGradient: true);
      c.restore();
    });
  });
}
