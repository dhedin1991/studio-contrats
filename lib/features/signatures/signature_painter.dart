import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../engine/model.dart' show kDefaultFont;
import '../../engine/signature.dart';
import '../stamps/stamp_painter.dart' show RenderedStamp;

/// Dessine un bloc de signature (tracé lissé ou image, ligne, nom, fonction, date).
class SignaturePainter extends CustomPainter {
  SignaturePainter(this.spec, {this.image, this.guide = false});

  final SignatureSpec spec;
  final ui.Image? image;
  final bool guide; // trace la ligne de repère dans l'éditeur

  @override
  void paint(Canvas canvas, Size size) {
    final totalH = spec.totalHeight;
    final scale = size.width / SignatureSpec.areaW;
    canvas.save();
    canvas.scale(scale);
    final color = Color(spec.colorValue);
    canvas.saveLayer(Rect.fromLTWH(-4, -4, SignatureSpec.areaW + 8, totalH + 8),
        Paint()..color = Colors.white.withValues(alpha: spec.opacity));

    if (spec.frame) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-2, -2, SignatureSpec.areaW + 4, totalH + 4), const Radius.circular(10)),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
    }
    if (spec.header.trim().isNotEmpty) {
      final hp = TextPainter(
        text: TextSpan(
            text: spec.header.trim(),
            style: TextStyle(color: color, fontFamily: kDefaultFont, fontSize: 15, fontStyle: FontStyle.italic, height: 1.0)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: SignatureSpec.areaW - 16);
      hp.paint(canvas, Offset((SignatureSpec.areaW - hp.width) / 2, 8));
      canvas.translate(0, spec.headerHeight);
    }
    final img = image;
    if (img != null) {
      final ar = img.width / img.height;
      var w = SignatureSpec.areaW, h = w / ar;
      if (h > SignatureSpec.areaH) {
        h = SignatureSpec.areaH;
        w = h * ar;
      }
      canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH((SignatureSpec.areaW - w) / 2, SignatureSpec.areaH - h, w, h),
          Paint()..filterQuality = FilterQuality.high);
    }

    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = spec.thickness
      ..isAntiAlias = true;
    for (final s in spec.strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(s.first, spec.thickness / 2, Paint()..color = color);
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length - 1; i++) {
        final mid = Offset((s[i].dx + s[i + 1].dx) / 2, (s[i].dy + s[i + 1].dy) / 2);
        path.quadraticBezierTo(s[i].dx, s[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(s.last.dx, s.last.dy);
      canvas.drawPath(path, pen);
    }

    var y = SignatureSpec.areaH + 4.0;
    if (spec.showLine) {
      final lp = Paint()
        ..color = color
        ..strokeWidth = 1.4;
      if (spec.dotted) {
        for (var x = 6.0; x < SignatureSpec.areaW - 6; x += 9) {
          canvas.drawCircle(Offset(x, y), 1.2, lp);
        }
      } else {
        canvas.drawLine(Offset(0, y), Offset(SignatureSpec.areaW, y), lp);
      }
    }
    y += 8;
    void line(String t, double size, FontWeight w) {
      if (t.trim().isEmpty) return;
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(color: color, fontFamily: kDefaultFont, fontSize: size, fontWeight: w, height: 1.0)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: SignatureSpec.areaW);
      tp.paint(canvas, Offset((SignatureSpec.areaW - tp.width) / 2, y));
      y += 24;
    }

    line(spec.name, 19, FontWeight.w700);
    line(spec.role, 15, FontWeight.w400);
    line(spec.date, 15, FontWeight.w400);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(SignaturePainter old) => true;
}

/// Image PNG transparente du bloc de signature.
Future<RenderedStamp> renderSignaturePng(SignatureSpec spec, {ui.Image? image, int pixelWidth = 800}) async {
  final h = (pixelWidth * spec.totalHeight / SignatureSpec.areaW).round();
  final rec = ui.PictureRecorder();
  SignaturePainter(spec, image: image).paint(Canvas(rec), Size(pixelWidth.toDouble(), h.toDouble()));
  final img = await rec.endRecording().toImage(pixelWidth, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return RenderedStamp(data!.buffer.asUint8List(), pixelWidth, h);
}
