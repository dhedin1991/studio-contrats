import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../engine/model.dart' show kDefaultFont;
import '../../engine/stamp.dart';

/// Dessine un cachet (formes, textes droits ou en arc de cercle, logo).
class StampPainter extends CustomPainter {
  StampPainter(this.spec, {this.logo});

  final StampSpec spec;
  final ui.Image? logo;

  @override
  void paint(Canvas canvas, Size size) {
    final box = spec.boxSize;
    final scale = math.min(size.width / box.w, size.height / box.h);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.rotate(spec.rotation * math.pi / 180);
    final f = spec.flatSize;
    final color = Color(spec.colorValue);
    final bounds = Rect.fromCenter(center: Offset.zero, width: f.w, height: f.h);
    canvas.saveLayer(
        bounds.inflate(8), Paint()..color = Colors.white.withValues(alpha: spec.opacity));

    // contour
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = spec.border
      ..isAntiAlias = true;
    final outer = bounds.deflate(spec.border / 2 + 1);
    final outerPath = _shapePath(outer);
    if (spec.fill) {
      canvas.drawPath(outerPath, Paint()..color = color.withValues(alpha: 0.08));
    }
    canvas.drawPath(outerPath, stroke);
    var inner = outer;
    if (spec.doubleBorder) {
      inner = outer.deflate(spec.border * 1.8 + 3);
      canvas.drawPath(_shapePath(inner), stroke..strokeWidth = math.max(1, spec.border * 0.45));
    }

    // logo
    final lg = logo;
    if (lg != null) {
      final side = math.min(f.w, f.h) * spec.logoScale;
      final ar = lg.width / lg.height;
      final w = ar >= 1 ? side : side * ar;
      final h = ar >= 1 ? side / ar : side;
      canvas.drawImageRect(
          lg,
          Rect.fromLTWH(0, 0, lg.width.toDouble(), lg.height.toDouble()),
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          Paint()..filterQuality = FilterQuality.high);
    }

    // textes
    final rIn = math.min(inner.width, inner.height) / 2;
    for (final t in spec.texts) {
      if (t.text.trim().isEmpty) continue;
      canvas.save();
      canvas.rotate(t.rotation * math.pi / 180);
      switch (t.mode) {
        case TextMode.straight:
          final tp = _tp(t.text, t, color);
          final maxW = inner.width * 0.96;
          var s = 1.0;
          if (tp.width > maxW) s = maxW / tp.width;
          canvas.translate(0, t.dy);
          canvas.scale(s);
          tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        case TextMode.arcTop || TextMode.arcBottom:
          _arc(canvas, t, color, rIn);
      }
      canvas.restore();
    }
    canvas.restore();
    canvas.restore();
  }

  Path _shapePath(Rect r) => switch (spec.shape) {
        StampShape.circle || StampShape.oval => (Path()..addOval(r)),
        StampShape.rect || StampShape.square => (Path()..addRect(r)),
        StampShape.rounded => (Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(18)))),
      };

  TextPainter _tp(String text, StampText t, Color color) => TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                color: color,
                fontFamily: kDefaultFont,
                fontSize: t.size,
                letterSpacing: t.spacing,
                fontWeight: t.bold ? FontWeight.w700 : FontWeight.w400,
                height: 1.0)),
        textDirection: TextDirection.ltr,
      )..layout();

  void _arc(Canvas canvas, StampText t, Color color, double rIn) {
    final chars = t.text.characters.toList();
    final glyphs = [for (final c in chars) _tp(c, t, color)];
    final h = glyphs.fold<double>(0, (m, g) => math.max(m, g.height));
    final top = t.mode == TextMode.arcTop;
    final margin = 4.0;
    // rayon de la ligne de base (haut) ou du bord des lettres (bas)
    var r = (top ? rIn - h - margin : rIn - h - margin) - t.dy;
    if (r < 10) r = 10;
    final adv = [for (final g in glyphs) g.width + t.spacing];
    final total = adv.fold<double>(0, (a, b) => a + b) / r;
    // ne dépasse pas un tour presque complet
    final k = total > 2 * math.pi * 0.95 ? (2 * math.pi * 0.95) / total : 1.0;
    var cursor = 0.0;
    for (var i = 0; i < glyphs.length; i++) {
      final g = glyphs[i];
      final mid = (cursor + adv[i] / 2) / r * k;
      cursor += adv[i];
      final a = top ? -math.pi / 2 - total * k / 2 + mid : math.pi / 2 + total * k / 2 - mid;
      canvas.save();
      canvas.translate(r * math.cos(a), r * math.sin(a));
      canvas.rotate(top ? a + math.pi / 2 : a - math.pi / 2);
      g.paint(canvas, Offset(-g.width / 2, top ? -g.height : 0));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StampPainter old) => true;
}

class RenderedStamp {
  const RenderedStamp(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

/// Produit l'image PNG transparente du cachet (utilisée dans les documents).
Future<RenderedStamp> renderStampPng(StampSpec spec, {ui.Image? logo, int pixelWidth = 800}) async {
  final box = spec.boxSize;
  final w = pixelWidth;
  final h = math.max(1, (pixelWidth * box.h / box.w).round());
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  StampPainter(spec, logo: logo).paint(canvas, Size(w.toDouble(), h.toDouble()));
  final img = await rec.endRecording().toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return RenderedStamp(data!.buffer.asUint8List(), w, h);
}
