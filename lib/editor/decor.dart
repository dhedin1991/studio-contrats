import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/design.dart';
import '../engine/elements.dart';
import '../engine/model.dart';
import 'paper_theme.dart';

/// Tout ce qui se dessine sur la page en plus du texte : éléments, en-tête, pied de page.
class PageDecor {
  const PageDecor({
    required this.elements,
    required this.header,
    required this.footer,
    this.images = const {},
    this.selectedId,
    this.designId = 'aucun',
    this.designPalette = 'marine',
  });

  final String designId;
  final String designPalette;

  final List<DocElement> elements;
  final HeaderConfig header;
  final FooterConfig footer;
  final Map<String, ui.Image> images;
  final String? selectedId;

  static PageDecor of(DocModel m, Map<String, ui.Image> images, {String? selectedId}) =>
      PageDecor(
          elements: m.elements,
          header: m.header,
          footer: m.footer,
          images: images,
          selectedId: selectedId,
          designId: m.designId,
          designPalette: m.designPalette);

  /// Identifiants des images utilisées par le document.
  static Set<String> assetIds(DocModel m) => {
        for (final e in m.elements)
          if (e.assetId != null) e.assetId!,
        if (m.header.logoAssetId != null) m.header.logoAssetId!,
      };
}

/// Calques derrière le texte ou devant, dans l'ordre de la liste.
void paintElements(Canvas canvas, PageSetup s, PageDecor d, int pageIndex,
    {required bool front, bool dark = false}) {
  for (final e in d.elements) {
    if (e.front != front || !e.appliesTo(pageIndex)) continue;
    _paintElement(canvas, s, e, d.images, dark);
  }
}

void paintSelection(Canvas canvas, PageSetup s, PageDecor d, int pageIndex, double scale) {
  for (final e in d.elements) {
    if (e.id != d.selectedId || !e.appliesTo(pageIndex)) continue;
    final r = e.fullPage ? Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight) : e.rect;
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.rotate(e.rotation * math.pi / 180);
    final box = Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height);
    canvas.drawRect(
        box,
        Paint()
          ..color = const Color(0xFF2F7BFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / scale);
    if (!e.locked && !e.fullPage) {
      final hs = 10 / scale;
      canvas.drawRect(Rect.fromCenter(center: box.bottomRight, width: hs, height: hs),
          Paint()..color = const Color(0xFF2F7BFF));
    }
    canvas.restore();
  }
}

void _paintElement(Canvas canvas, PageSetup s, DocElement e, Map<String, ui.Image> images, bool dark) {
  final r = e.fullPage ? Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight) : e.rect;
  canvas.save();
  canvas.translate(r.center.dx, r.center.dy);
  canvas.rotate(e.rotation * math.pi / 180);
  final dst = Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height);
  if (e.kind == ElementKind.image) {
    final img = e.assetId == null ? null : images[e.assetId];
    if (img == null) {
      canvas.drawRect(dst, Paint()..color = const Color(0x22808080));
    } else {
      var src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      if (e.fullPage) {
        // Remplit la page sans déformer l'image (recadrage centré).
        final sa = src.width / src.height, da = dst.width / dst.height;
        if (sa > da) {
          final w = src.height * da;
          src = Rect.fromLTWH((src.width - w) / 2, 0, w, src.height);
        } else {
          final h = src.width / da;
          src = Rect.fromLTWH(0, (src.height - h) / 2, src.width, h);
        }
      }
      canvas.drawImageRect(
          img,
          src,
          dst,
          Paint()
            ..filterQuality = FilterQuality.high
            ..color = Color.fromRGBO(255, 255, 255, e.opacity));
    }
  } else {
    final base = dark ? paperColor(Color(e.colorValue)) : Color(e.colorValue);
    final tp = TextPainter(
      text: TextSpan(
        text: e.text,
        style: TextStyle(
          fontFamily: kDefaultFont,
          fontSize: e.fontSize,
          fontWeight: FontWeight.w700,
          color: base.withValues(alpha: e.opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  }
  canvas.restore();
}

TextPainter _tp(String text, double size, Color color,
    {FontWeight weight = FontWeight.w400, double? maxWidth, TextAlign align = TextAlign.left}) {
  final p = TextPainter(
    text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: kDefaultFont, fontSize: size, color: color, fontWeight: weight)),
    textDirection: TextDirection.ltr,
    textAlign: align,
  );
  p.layout(maxWidth: maxWidth ?? double.infinity);
  return p;
}

/// Opérations de dessin neutres : une seule description de l'en-tête, du pied de page et de la
/// numérotation, exécutée à l'écran (Canvas) comme dans l'export PDF.
sealed class DecorOp {
  const DecorOp();
}

class TextOp extends DecorOp {
  const TextOp(this.text, this.left, this.top, this.size, this.colorValue, {this.bold = false});

  final String text;
  final double left;
  final double top; // haut de la boîte de texte (hauteur de ligne par défaut)
  final double size;
  final int colorValue;
  final bool bold;
}

class RectOp extends DecorOp {
  const RectOp(this.rect, this.colorValue);

  final Rect rect;
  final int colorValue;
}

class LineOp extends DecorOp {
  const LineOp(this.a, this.b, this.colorValue, this.width);

  final Offset a;
  final Offset b;
  final int colorValue;
  final double width;
}

class ImageOp extends DecorOp {
  const ImageOp(this.assetId, this.rect);

  final String assetId;
  final Rect rect;
}

/// Hauteur de la boîte de texte (et position de la ligne de base) d'un texte du décor.
({double width, double height, double baseline}) measureText(String text, double size,
    {bool bold = false, double? maxWidth}) {
  final p = _tp(text, size, const Color(0xFF000000),
      weight: bold ? FontWeight.w700 : FontWeight.w400, maxWidth: maxWidth);
  return (
    width: p.width,
    height: p.height,
    baseline: p.computeDistanceToActualBaseline(TextBaseline.alphabetic)
  );
}

/// Opérations de l'en-tête selon le modèle choisi.
List<DecorOp> headerOps(PageSetup s, PageDecor d, int pageIndex) {
  final h = d.header;
  if (!h.showsOn(pageIndex)) return const [];
  final ops = <DecorOp>[];
  final color = h.colorValue;
  final left = s.marginLeft, width = s.contentWidth;
  final logo = h.logoAssetId == null ? null : d.images[h.logoAssetId];
  final logoH = h.logoAssetId != null ? h.logoSize : 0.0;
  final logoW = logo == null ? logoH : logoH * logo.width / logo.height;
  final band = h.template == 2;
  final fg = band ? 0xFFFFFFFF : color;
  var y = h.topOffset;

  void drawLogo(double x, double yy) {
    if (h.logoAssetId == null) return;
    ops.add(ImageOp(h.logoAssetId!, Rect.fromLTWH(x, yy, logoW, logoH)));
  }

  /// Lignes de texte alignées dans [x0, x0 + w].
  void drawLines(double x0, double w, double yy, TextAlign al) {
    for (var i = 0; i < h.lines.length; i++) {
      final isCompany = i == 0 && h.company.trim().isNotEmpty;
      final size = isCompany ? h.fontSize + 3 : h.fontSize;
      final m = measureText(h.lines[i], size, bold: isCompany, maxWidth: w);
      final dx = switch (al) {
        TextAlign.right => x0 + w - m.width,
        TextAlign.center => x0 + (w - m.width) / 2,
        _ => x0,
      };
      ops.add(TextOp(h.lines[i], dx, yy, size, fg, bold: isCompany));
      yy += h.fontSize * 1.3 + (isCompany ? 3 : 0);
    }
  }

  switch (h.template) {
    case 1:
      if (h.logoAssetId != null) {
        drawLogo(left + (width - logoW) / 2, y);
        y += logoH + (h.lines.isNotEmpty ? 4 : 0);
      }
      drawLines(left, width, y, TextAlign.center);
    case 2:
      ops.add(RectOp(Rect.fromLTWH(0, y - 10, s.pageWidth, h.height), color));
      drawLogo(left, y);
      final tw = width - (h.logoAssetId != null ? logoW + 12 : 0);
      drawLines(left + width - tw, tw, y, TextAlign.right);
    case 3:
      if (h.logoAssetId != null) {
        drawLogo(left, y);
        y += logoH + (h.lines.isNotEmpty ? 4 : 0);
      }
      drawLines(left, width, y, TextAlign.left);
    default:
      drawLogo(left, y);
      final tw = width - (h.logoAssetId != null ? logoW + 12 : 0);
      drawLines(left + width - tw, tw, y, TextAlign.right);
  }
  if (h.showRule && !band) {
    final ry = h.topOffset + h.height - 4;
    ops.add(LineOp(Offset(left, ry), Offset(left + width, ry), color, 0.8));
  }
  return ops;
}

/// Décor du design de page (cadres, bandeaux, filets), dessiné sous le texte.
List<DecorOp> designOps(PageSetup s, String designId, String paletteId) {
  if (designId == 'aucun') return const [];
  final pal = paletteById(paletteId);
  final c1 = pal.primary, c2 = pal.accent;
  final w = s.pageWidth, h = s.pageHeight;
  final ops = <DecorOp>[];
  void frame(double inset, double lw, int color) {
    final r = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    ops
      ..add(LineOp(r.topLeft, r.topRight, color, lw))
      ..add(LineOp(r.topRight, r.bottomRight, color, lw))
      ..add(LineOp(r.bottomRight, r.bottomLeft, color, lw))
      ..add(LineOp(r.bottomLeft, r.topLeft, color, lw));
  }

  void square(double cx, double cy, double sz, int color) =>
      ops.add(RectOp(Rect.fromCenter(center: Offset(cx, cy), width: sz, height: sz), color));

  switch (designId) {
    case 'prestige':
      frame(26, 1.8, c1);
      frame(33, 0.6, c2);
      for (final p in [Offset(26, 26), Offset(w - 26, 26), Offset(26, h - 26), Offset(w - 26, h - 26)]) {
        square(p.dx, p.dy, 9, c2);
      }
      ops.add(RectOp(Rect.fromCenter(center: Offset(w / 2, 26), width: 70, height: 3), c2));
      ops.add(RectOp(Rect.fromCenter(center: Offset(w / 2, h - 26), width: 70, height: 3), c2));
    case 'institution':
      ops
        ..add(RectOp(Rect.fromLTWH(0, 0, 26, h), c1))
        ..add(RectOp(Rect.fromLTWH(32, 0, 3, h), c2))
        ..add(RectOp(Rect.fromLTWH(26, 0, 6, 120), c2));
    case 'moderne':
      ops
        ..add(RectOp(Rect.fromLTWH(0, 0, w, 30), c1))
        ..add(RectOp(Rect.fromLTWH(s.marginLeft, 30, 90, 6), c2))
        ..add(RectOp(Rect.fromLTWH(0, h - 10, w, 10), c1))
        ..add(RectOp(Rect.fromLTWH(0, h - 14, w, 2), c2));
    case 'classique':
      frame(30, 1.0, c1);
      frame(35, 0.4, c1);
    case 'elegance':
      for (final y in [30.0, h - 30]) {
        ops
          ..add(LineOp(Offset(s.marginLeft, y), Offset(w - s.marginRight, y), c1, 1.6))
          ..add(LineOp(Offset(s.marginLeft, y + (y < h / 2 ? 5 : -5)), Offset(w - s.marginRight, y + (y < h / 2 ? 5 : -5)), c2, 0.6));
        square(w / 2, y + (y < h / 2 ? 2.5 : -2.5), 9, c2);
      }
    case 'notarial':
      final xl = s.marginLeft - 12, xr = w - s.marginRight + 12;
      ops
        ..add(LineOp(Offset(xl, 36), Offset(xl, h - 36), c1, 0.9))
        ..add(LineOp(Offset(xr, 36), Offset(xr, h - 36), c1, 0.9))
        ..add(LineOp(Offset(xl - 3, 36), Offset(xl - 3, h - 36), c2, 0.4))
        ..add(LineOp(Offset(xr + 3, 36), Offset(xr + 3, h - 36), c2, 0.4))
        ..add(LineOp(Offset(xl - 3, 36), Offset(xr + 3, 36), c1, 1.4))
        ..add(LineOp(Offset(xl - 3, h - 36), Offset(xr + 3, h - 36), c1, 1.4));
    case 'corporate':
      ops
        ..add(RectOp(const Rect.fromLTWH(0, 0, 150, 12), c1))
        ..add(RectOp(const Rect.fromLTWH(150, 0, 40, 12), c2))
        ..add(RectOp(Rect.fromLTWH(0, h - 16, w, 16), c1))
        ..add(RectOp(Rect.fromLTWH(w - 190, h - 16, 40, 16), c2));
    case 'horizon':
      ops
        ..add(RectOp(Rect.fromLTWH(0, 0, w, 62), c1))
        ..add(RectOp(Rect.fromLTWH(s.marginLeft, 62, 110, 7), c2))
        ..add(RectOp(Rect.fromLTWH(w - 64, 0, 64, 62), c2))
        ..add(RectOp(Rect.fromLTWH(0, h - 8, w, 8), c1))
        ..add(RectOp(Rect.fromLTWH(w - 140, h - 8, 140, 8), c2));
    case 'aurore':
      ops
        ..add(RectOp(Rect.fromLTWH(0, 0, 44, h), c1))
        ..add(RectOp(Rect.fromLTWH(44, 0, 5, h), c2))
        ..add(RectOp(Rect.fromLTWH(0, 0, 44, 150), c2))
        ..add(LineOp(Offset(s.marginLeft, h - 42), Offset(w - s.marginRight, h - 42), c1, 0.6));
    case 'ardoise':
      ops
        ..add(RectOp(Rect.fromLTWH(0, 0, w * 0.62, 10), c1))
        ..add(RectOp(Rect.fromLTWH(w * 0.62, 0, w * 0.38, 10), c2))
        ..add(RectOp(Rect.fromLTWH(0, h - 10, w * 0.38, 10), c2))
        ..add(RectOp(Rect.fromLTWH(w * 0.38, h - 10, w * 0.62, 10), c1));
    case 'geometrique':
      final q = (s.marginRight < s.marginLeft ? s.marginRight : s.marginLeft).clamp(24.0, 62.0) - 6;
      ops
        // Les carrés restent dans les marges : ils ne recouvrent jamais l'en-tête ni le pied de page.
        ..add(RectOp(Rect.fromLTWH(w - q, 0, q, q), c1))
        ..add(RectOp(Rect.fromLTWH(w - q, q, q * 0.45, q * 0.45), c2))
        ..add(RectOp(Rect.fromLTWH(0, h - q, q, q), c1))
        ..add(RectOp(Rect.fromLTWH(0, h - q - q * 0.45, q * 0.45, q * 0.45), c2))
        ..add(LineOp(Offset(s.marginLeft, h - 38), Offset(w - s.marginRight, h - 38), c1, 0.5));
    case 'minimal':
      ops
        ..add(RectOp(Rect.fromLTWH(s.marginLeft, 34, 64, 5), c2))
        ..add(LineOp(Offset(s.marginLeft, h - 40), Offset(w - s.marginRight, h - 40), c1, 0.5));
  }
  return ops;
}

List<DecorOp> footerOps(PageSetup s, PageDecor d, int pageIndex) {
  final f = d.footer;
  if (!f.showsOn(pageIndex)) return const [];
  final ops = <DecorOp>[];
  var y = s.pageHeight - f.reserve + 14;
  if (f.showRule) {
    ops.add(LineOp(Offset(s.marginLeft, y - 4), Offset(s.pageWidth - s.marginRight, y - 4), f.colorValue, 0.6));
  }
  for (final line in f.lines) {
    final m = measureText(line, f.fontSize, maxWidth: s.contentWidth);
    final dx = switch (f.align) {
      0 => s.marginLeft,
      2 => s.pageWidth - s.marginRight - m.width,
      _ => s.marginLeft + (s.contentWidth - m.width) / 2,
    };
    ops.add(TextOp(line, dx, y, f.fontSize, f.colorValue));
    y += f.fontSize * 1.3;
  }
  return ops;
}

/// « Page n / N » en bas de page.
List<DecorOp> pageNumberOps(PageSetup s, int pageIndex, int pageCount) {
  if (!s.showPageNumbers) return const [];
  final text = 'Page ${pageIndex + 1} / $pageCount';
  final m = measureText(text, 9);
  return [
    TextOp(text, (s.pageWidth - m.width) / 2, s.pageHeight - s.marginBottom / 2 - m.height / 2, 9, 0xFF666666)
  ];
}

void runOps(Canvas canvas, List<DecorOp> ops, Map<String, ui.Image> images, {bool dark = false}) {
  Color col(int v) => dark ? paperColor(Color(v)) : Color(v);
  Color fill(int v) => dark ? paperFill(Color(v)) : Color(v);
  for (final op in ops) {
    switch (op) {
      case TextOp():
        _tp(op.text, op.size, col(op.colorValue), weight: op.bold ? FontWeight.w700 : FontWeight.w400)
            .paint(canvas, Offset(op.left, op.top));
      case RectOp():
        canvas.drawRect(op.rect, Paint()..color = fill(op.colorValue));
      case LineOp():
        canvas.drawLine(op.a, op.b, Paint()
          ..color = col(op.colorValue)
          ..strokeWidth = op.width);
      case ImageOp():
        final img = images[op.assetId];
        if (img == null) {
          canvas.drawRect(op.rect, Paint()..color = const Color(0x22808080));
        } else {
          canvas.drawImageRect(
              img,
              Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
              op.rect,
              Paint()..filterQuality = FilterQuality.high);
        }
    }
  }
}

void paintDesign(Canvas canvas, PageSetup s, PageDecor d, {bool dark = false}) =>
    runOps(canvas, designOps(s, d.designId, d.designPalette), const {}, dark: dark);

void paintHeader(Canvas canvas, PageSetup s, PageDecor d, int pageIndex, {bool dark = false}) =>
    runOps(canvas, headerOps(s, d, pageIndex), d.images, dark: dark);

void paintFooter(Canvas canvas, PageSetup s, PageDecor d, int pageIndex, {bool dark = false}) =>
    runOps(canvas, footerOps(s, d, pageIndex), d.images, dark: dark);

void paintPageNumber(Canvas canvas, PageSetup s, int pageIndex, int pageCount, {bool dark = false}) =>
    runOps(canvas, pageNumberOps(s, pageIndex, pageCount), const {}, dark: dark);

/// Dimensions (points) d'un filigrane texte, utilisées pour le cadre de sélection.
Size measureWatermark(String text, double fontSize) {
  final tp = TextPainter(
    text: TextSpan(
        text: text.isEmpty ? ' ' : text,
        style: TextStyle(fontFamily: kDefaultFont, fontSize: fontSize, fontWeight: FontWeight.w700)),
    textDirection: TextDirection.ltr,
  )..layout();
  return Size(tp.width, tp.height);
}
