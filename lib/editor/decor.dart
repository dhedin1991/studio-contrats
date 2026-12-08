import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/elements.dart';
import '../engine/model.dart';

/// Tout ce qui se dessine sur la page en plus du texte : éléments, en-tête, pied de page.
class PageDecor {
  const PageDecor({
    required this.elements,
    required this.header,
    required this.footer,
    this.images = const {},
    this.selectedId,
  });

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
          selectedId: selectedId);

  /// Identifiants des images utilisées par le document.
  static Set<String> assetIds(DocModel m) => {
        for (final e in m.elements)
          if (e.assetId != null) e.assetId!,
        if (m.header.logoAssetId != null) m.header.logoAssetId!,
      };
}

/// Calques derrière le texte ou devant, dans l'ordre de la liste.
void paintElements(Canvas canvas, PageSetup s, PageDecor d, int pageIndex,
    {required bool front}) {
  for (final e in d.elements) {
    if (e.front != front || !e.appliesTo(pageIndex)) continue;
    _paintElement(canvas, s, e, d.images);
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

void _paintElement(Canvas canvas, PageSetup s, DocElement e, Map<String, ui.Image> images) {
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
    final base = Color(e.colorValue);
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

/// En-tête selon le modèle choisi.
void paintHeader(Canvas canvas, PageSetup s, PageDecor d, int pageIndex) {
  final h = d.header;
  if (!h.showsOn(pageIndex)) return;
  final color = Color(h.colorValue);
  final left = s.marginLeft, width = s.contentWidth;
  final logo = h.logoAssetId == null ? null : d.images[h.logoAssetId];
  final logoH = h.logoAssetId != null ? h.logoSize : 0.0;
  final logoW = logo == null ? logoH : logoH * logo.width / logo.height;
  final band = h.template == 2;
  final fg = band ? Colors.white : color;
  var y = HeaderConfig.top;

  void drawLogo(double x, double yy) {
    if (h.logoAssetId == null) return;
    if (logo == null) {
      canvas.drawRect(Rect.fromLTWH(x, yy, logoW, logoH), Paint()..color = const Color(0x22808080));
      return;
    }
    canvas.drawImageRect(
        logo,
        Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
        Rect.fromLTWH(x, yy, logoW, logoH),
        Paint()..filterQuality = FilterQuality.high);
  }

  /// Dessine les lignes de texte, alignées dans [x0, x0 + w].
  double drawLines(double x0, double w, double yy, TextAlign al) {
    for (var i = 0; i < h.lines.length; i++) {
      final isCompany = i == 0 && h.company.trim().isNotEmpty;
      final tp = _tp(h.lines[i], isCompany ? h.fontSize + 3 : h.fontSize, fg,
          weight: isCompany ? FontWeight.w700 : FontWeight.w400, maxWidth: w, align: al);
      final dx = switch (al) {
        TextAlign.right => x0 + w - tp.width,
        TextAlign.center => x0 + (w - tp.width) / 2,
        _ => x0,
      };
      tp.paint(canvas, Offset(dx, yy));
      yy += h.fontSize * 1.3 + (isCompany ? 3 : 0);
    }
    return yy;
  }

  switch (h.template) {
    case 1:
      if (h.logoAssetId != null) {
        drawLogo(left + (width - logoW) / 2, y);
        y += logoH + (h.lines.isNotEmpty ? 4 : 0);
      }
      drawLines(left, width, y, TextAlign.center);
    case 2:
      final bandH = h.height;
      canvas.drawRect(Rect.fromLTWH(0, y - 10, s.pageWidth, bandH), Paint()..color = color);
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
    final ry = HeaderConfig.top + h.height - 4;
    canvas.drawLine(Offset(left, ry), Offset(left + width, ry),
        Paint()
          ..color = color
          ..strokeWidth = 0.8);
  }
}

void paintFooter(Canvas canvas, PageSetup s, PageDecor d, int pageIndex) {
  final f = d.footer;
  if (!f.showsOn(pageIndex)) return;
  final color = Color(f.colorValue);
  final h = f.lines.length * f.fontSize * 1.3;
  var y = s.pageHeight - f.reserve + 14;
  if (f.showRule) {
    canvas.drawLine(Offset(s.marginLeft, y - 4), Offset(s.pageWidth - s.marginRight, y - 4),
        Paint()
          ..color = color
          ..strokeWidth = 0.6);
  }
  for (final line in f.lines) {
    final tp = _tp(line, f.fontSize, color, maxWidth: s.contentWidth);
    final dx = switch (f.align) {
      0 => s.marginLeft,
      2 => s.pageWidth - s.marginRight - tp.width,
      _ => s.marginLeft + (s.contentWidth - tp.width) / 2,
    };
    tp.paint(canvas, Offset(dx, y));
    y += f.fontSize * 1.3;
  }
  assert(h >= 0);
}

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
