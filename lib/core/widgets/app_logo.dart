import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Les six logos proposés (le D est celui par défaut).
const kLogoIds = ['A', 'B', 'C', 'D', 'E', 'F'];

const kLogoNames = {
  'A': 'Monogramme S',
  'B': 'Page pliée',
  'C': 'Sceau validé',
  'D': 'Écu',
  'E': 'Signature',
  'F': 'Couches',
};

const kDefaultLogo = 'D';

/// Logo du logiciel (dessiné en code, net à toutes les tailles). Sans [variant],
/// utilise le logo choisi dans les Paramètres.
class AppLogo extends ConsumerWidget {
  const AppLogo({super.key, this.size = 24, this.variant});

  final double size;
  final String? variant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String chosen = ref.watch(settingsProvider.select<String>((s) => s.logo));
    return LogoMark(id: variant ?? chosen, size: size);
  }
}

class LogoMark extends StatelessWidget {
  const LogoMark({super.key, required this.id, this.size = 24});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: LogoPainter(id, s.primary, s.onPrimary, s.secondary),
    );
  }
}

class LogoPainter extends CustomPainter {
  LogoPainter(this.id, this.main, this.paper, this.gold);

  final String id;
  final Color main;
  final Color paper;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    Offset o(double x, double y) => Offset(x * k, y * k);
    Paint fill(Color c) => Paint()..color = c;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path poly(List<List<double>> pts) {
      final p = Path()..moveTo(pts[0][0] * k, pts[0][1] * k);
      for (final q in pts.skip(1)) {
        p.lineTo(q[0] * k, q[1] * k);
      }
      return p..close();
    }

    switch (id) {
      case 'A':
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(8 * k, 8 * k, 84 * k, 84 * k), Radius.circular(14 * k)),
            fill(main));
        final s = Path()
          ..moveTo(60 * k, 30 * k)
          ..lineTo(40 * k, 30 * k)
          ..arcToPoint(o(40, 50), radius: Radius.circular(10 * k), clockwise: false)
          ..lineTo(60 * k, 50 * k)
          ..arcToPoint(o(60, 70), radius: Radius.circular(10 * k))
          ..lineTo(38 * k, 70 * k);
        canvas.drawPath(s, stroke(paper, 7));
        canvas.drawCircle(o(74, 26), 5 * k, fill(gold));
      case 'B':
        canvas.drawPath(poly([[26, 10], [60, 10], [80, 30], [80, 90], [26, 90]]), fill(main));
        canvas.drawPath(poly([[60, 10], [60, 30], [80, 30]]), fill(gold));
        for (final y in [52.0, 62.0]) {
          canvas.drawLine(o(36, y), o(70, y), stroke(paper, 4));
        }
        canvas.drawLine(o(36, 72), o(56, 72), stroke(paper, 4));
      case 'C':
        canvas.drawCircle(o(50, 50), 40 * k, stroke(main, 5));
        canvas.drawCircle(o(50, 50), 30 * k, stroke(gold, 2));
        canvas.drawPath(
            Path()
              ..moveTo(34 * k, 56 * k)
              ..lineTo(46 * k, 68 * k)
              ..lineTo(68 * k, 38 * k),
            stroke(main, 7));
      case 'D':
        final shield = Path()
          ..moveTo(50 * k, 8 * k)
          ..lineTo(88 * k, 24 * k)
          ..lineTo(88 * k, 52 * k)
          ..cubicTo(88 * k, 74 * k, 72 * k, 88 * k, 50 * k, 94 * k)
          ..cubicTo(28 * k, 88 * k, 12 * k, 74 * k, 12 * k, 52 * k)
          ..lineTo(12 * k, 24 * k)
          ..close();
        canvas.drawPath(shield, fill(main));
        canvas.drawPath(poly([[50, 8], [88, 24], [88, 28], [50, 12], [12, 28], [12, 24]]), fill(gold));
        canvas.drawLine(o(34, 42), o(66, 42), stroke(paper, 5));
        canvas.drawLine(o(34, 54), o(66, 54), stroke(paper, 5));
        canvas.drawLine(o(34, 66), o(54, 66), stroke(paper, 5));
      case 'E':
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(14 * k, 14 * k, 72 * k, 72 * k), Radius.circular(4 * k)),
            stroke(main, 5));
        canvas.drawPath(
            Path()
              ..moveTo(30 * k, 64 * k)
              ..cubicTo(38 * k, 40 * k, 44 * k, 34 * k, 48 * k, 34 * k)
              ..cubicTo(52 * k, 34 * k, 50 * k, 52 * k, 56 * k, 52 * k)
              ..cubicTo(62 * k, 52 * k, 64 * k, 44 * k, 70 * k, 38 * k),
            stroke(gold, 5));
        canvas.drawLine(o(30, 76), o(70, 76), stroke(main, 4));
      case 'F':
        canvas.drawPath(poly([[18, 30], [50, 14], [82, 30], [50, 46]]), fill(main));
        canvas.drawPath(
            Path()
              ..moveTo(18 * k, 46 * k)
              ..lineTo(50 * k, 62 * k)
              ..lineTo(82 * k, 46 * k),
            stroke(gold, 6));
        canvas.drawPath(
            Path()
              ..moveTo(18 * k, 62 * k)
              ..lineTo(50 * k, 78 * k)
              ..lineTo(82 * k, 62 * k),
            stroke(main, 6));
    }
  }

  @override
  bool shouldRepaint(covariant LogoPainter old) =>
      old.id != id || old.main != main || old.paper != paper || old.gold != gold;
}
