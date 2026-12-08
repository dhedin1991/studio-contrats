import 'package:flutter/material.dart';

/// Logo du logiciel (dessiné en code, net à toutes les tailles).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(s.primary, s.onPrimary, s.secondary),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.bg, this.fg, this.dot);

  final Color bg;
  final Color fg;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(8 * k, 8 * k, 84 * k, 84 * k), Radius.circular(14 * k)),
        Paint()..color = bg);
    final path = Path()
      ..moveTo(60 * k, 30 * k)
      ..lineTo(40 * k, 30 * k)
      ..arcToPoint(Offset(40 * k, 50 * k), radius: Radius.circular(10 * k), clockwise: false)
      ..lineTo(60 * k, 50 * k)
      ..arcToPoint(Offset(60 * k, 70 * k), radius: Radius.circular(10 * k))
      ..lineTo(38 * k, 70 * k);
    canvas.drawPath(
        path,
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * k
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(Offset(74 * k, 26 * k), 5 * k, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.bg != bg || old.fg != fg || old.dot != dot;
}
