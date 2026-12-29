import 'dart:io' show zlib;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show TextSelection, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../editor/decor.dart';
import '../engine/elements.dart';
import '../engine/layout.dart';
import '../engine/model.dart';

/// Export PDF : le texte est dessiné mot à mot aux positions exactes calculées par la mise en
/// page de l'aperçu (mêmes polices, mêmes césures), les images gardent leurs octets d'origine.

String _fontAsset(CharStyle s) {
  final style = s.bold && s.italic ? 'BoldItalic' : s.bold ? 'Bold' : s.italic ? 'Italic' : 'Regular';
  final family = kFonts.containsKey(s.font) ? s.font : kDefaultFont;
  return 'assets/fonts/$family-$style.ttf';
}

typedef FontLoader = Future<ByteData> Function(String asset);

class PdfExporter {
  PdfExporter({FontLoader? loadFont}) : _load = loadFont ?? rootBundle.load;

  final FontLoader _load;
  final Map<String, PdfTtfFont> _fonts = {};
  final Map<String, PdfImage> _imgs = {};

  Future<PdfTtfFont> _font(PdfDocument doc, CharStyle s) async {
    final asset = _fontAsset(s);
    final f = _fonts[asset];
    if (f != null) return f;
    return _fonts[asset] = PdfTtfFont(doc, await _load(asset));
  }

  /// [assets] : octets des images (PNG, JPEG…) par identifiant. [pages] : numéros (0-indexés) à exporter.
  Future<Uint8List> build(DocModel source, Map<String, Uint8List> assets, {Set<int>? pages}) async {
    final model = source.resolved();
    final layout = paginate(source);
    final setup = layout.setup;

    // Images décodées (dimensions pour l'en-tête) + objets PDF
    final decoded = <String, ui.Image>{};
    for (final e in assets.entries) {
      try {
        final codec = await ui.instantiateImageCodec(e.value);
        decoded[e.key] = (await codec.getNextFrame()).image;
      } catch (_) {}
    }
    final decor = PageDecor.of(model, decoded);

    final doc = PdfDocument(deflate: zlib.encode);
    final format = PdfPageFormat(setup.pageWidth, setup.pageHeight);

    for (var i = 0; i < layout.pageCount; i++) {
      if (pages != null && !pages.contains(i)) continue;
      final page = PdfPage(doc, pageFormat: format);
      final g = page.getGraphics();
      _page = page;
      final h = setup.pageHeight;

      await _ops(doc, g, designOps(setup, decor.designId, decor.designPalette), decor, assets, h);
      await _elements(doc, g, setup, decor, assets, i, h, front: false);
      for (final it in layout.pages[i]) {
        if (it is PlacedText) {
          final tp = buildPainter(it.runs, width: it.rect.width, align: it.align, lineHeight: it.lineHeight);
          await _paragraph(doc, g, tp, it.runs, it.rect.topLeft, h);
          if (it.marker != null && it.markerStyle != null) {
            final mp = fp.TextPainter(
              text: fp.TextSpan(text: it.marker, style: toTextStyle(it.markerStyle!, lineHeight: it.lineHeight)),
              textDirection: ui.TextDirection.ltr,
            )..layout();
            final top = it.rect.top;
            await _drawString(doc, g, it.markerStyle!, it.marker!, it.rect.left - kListIndent + 2,
                h - (top + mp.computeDistanceToActualBaseline(ui.TextBaseline.alphabetic)));
          }
        } else if (it is PlacedTable) {
          for (final c in it.cells) {
            if (c.fill != null) {
              g
                ..setFillColor(PdfColor.fromInt(c.fill!))
                ..drawRect(c.rect.left, h - c.rect.bottom, c.rect.width, c.rect.height)
                ..fillPath();
            }
            if (it.borders) {
              g
                ..setStrokeColor(PdfColor.fromInt(0xFF555555))
                ..setLineWidth(0.6)
                ..drawRect(c.rect.left, h - c.rect.bottom, c.rect.width, c.rect.height)
                ..strokePath();
            }
            final tp = buildPainter(c.runs, width: c.rect.width - 2 * kCellPadding);
            await _paragraph(doc, g, tp, c.runs, c.rect.topLeft + const ui.Offset(kCellPadding, kCellPadding), h);
          }
        }
      }
      await _elements(doc, g, setup, decor, assets, i, h, front: true);
      await _ops(doc, g, headerOps(setup, decor, i), decor, assets, h);
      await _ops(doc, g, footerOps(setup, decor, i), decor, assets, h);
      await _ops(doc, g, pageNumberOps(setup, i, layout.pageCount), decor, assets, h);
    }
    final bytes = await doc.save();
    for (final im in decoded.values) {
      im.dispose();
    }
    return Uint8List.fromList(bytes);
  }

  Future<void> _drawString(PdfDocument doc, PdfGraphics g, CharStyle st, String text, double x, double y) async {
    g.setFillColor(PdfColor.fromInt(st.color));
    g.drawString(await _font(doc, st), st.size, text, x, y);
  }

  /// Dessine un paragraphe déjà mis en page par [tp], ligne par ligne et mot par mot.
  PdfPage? _page;

  Future<void> _paragraph(PdfDocument doc, PdfGraphics g, fp.TextPainter tp, List<TextRun> runs,
      ui.Offset origin, double pageH) async {
    final full = runs.map((r) => r.text).join();
    if (full.trim().isEmpty) return;
    // bornes des segments de style
    final bounds = <({int s, int e, CharStyle st})>[];
    var pos = 0;
    for (final r in runs) {
      if (r.text.isNotEmpty) bounds.add((s: pos, e: pos + r.text.length, st: r.style));
      pos += r.text.length;
    }
    final metrics = tp.computeLineMetrics();
    var offset = 0;
    var line = 0;
    while (offset < full.length && line < metrics.length) {
      final range = tp.getLineBoundary(ui.TextPosition(offset: offset));
      final ls = math.max(range.start, offset);
      final le = math.max(range.end, ls + 1).clamp(0, full.length);
      final baselineY = origin.dy + metrics[line].baseline;
      for (final b in bounds) {
        final a = math.max(b.s, ls), z = math.min(b.e, le);
        if (a >= z) continue;
        if (b.st.highlight != 0) {
          final hb = tp.getBoxesForSelection(TextSelection(baseOffset: a, extentOffset: z));
          if (hb.isNotEmpty) {
            g
              ..setFillColor(PdfColor.fromInt(b.st.highlight))
              ..drawRect(origin.dx + hb.first.left, pageH - (baselineY + b.st.size * 0.25), hb.last.right - hb.first.left, b.st.size * 1.2)
              ..fillPath();
          }
        }
        if (b.st.link != null && _page != null) {
          final lb = tp.getBoxesForSelection(TextSelection(baseOffset: a, extentOffset: z));
          if (lb.isNotEmpty) {
            final x0 = origin.dx + lb.first.left, x1 = origin.dx + lb.last.right;
            PdfAnnot(_page!, PdfAnnotUrlLink(rect: PdfRect(x0, pageH - (baselineY + b.st.size * 0.25), x1 - x0, b.st.size * 1.2), url: b.st.link!));
          }
        }
        // mots du segment (les espaces ne sont pas dessinés : chaque mot est positionné)
        var i = a;
        while (i < z) {
          while (i < z && full[i].trim().isEmpty) {
            i++;
          }
          var j = i;
          while (j < z && full[j].trim().isNotEmpty) {
            j++;
          }
          if (j > i) {
            final boxes = tp.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: j));
            if (boxes.isNotEmpty) {
              await _drawString(doc, g, b.st, full.substring(i, j), origin.dx + boxes.first.left, pageH - baselineY);
            }
          }
          i = j;
        }
        if (b.st.strike) {
          var zs = z;
          while (zs > a && full[zs - 1].trim().isEmpty) {
            zs--;
          }
          final sb = zs > a ? tp.getBoxesForSelection(TextSelection(baseOffset: a, extentOffset: zs)) : const <ui.TextBox>[];
          if (sb.isNotEmpty) {
            final y = pageH - (baselineY - b.st.size * 0.3);
            g
              ..setStrokeColor(PdfColor.fromInt(b.st.color))
              ..setLineWidth(math.max(0.5, b.st.size / 16))
              ..moveTo(origin.dx + sb.first.left, y)
              ..lineTo(origin.dx + sb.last.right, y)
              ..strokePath();
          }
        }
        if (b.st.underline) {
          var za = z;
          while (za > a && full[za - 1].trim().isEmpty) {
            za--;
          }
          if (za > a) {
            final boxes = tp.getBoxesForSelection(TextSelection(baseOffset: a, extentOffset: za));
            if (boxes.isNotEmpty) {
              final y = pageH - (baselineY + b.st.size * 0.12);
              g
                ..setStrokeColor(PdfColor.fromInt(b.st.color))
                ..setLineWidth(math.max(0.5, b.st.size / 16))
                ..moveTo(origin.dx + boxes.first.left, y)
                ..lineTo(origin.dx + boxes.last.right, y)
                ..strokePath();
            }
          }
        }
      }
      offset = le;
      line++;
    }
  }

  PdfImage? _image(PdfDocument doc, Map<String, Uint8List> assets, String id) {
    final cached = _imgs[id];
    if (cached != null) return cached;
    final bytes = assets[id];
    if (bytes == null) return null;
    try {
      return _imgs[id] = PdfImage.file(doc, bytes: bytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _elements(PdfDocument doc, PdfGraphics g, PageSetup s, PageDecor d,
      Map<String, Uint8List> assets, int pageIndex, double h,
      {required bool front}) async {
    for (final e in d.elements) {
      if (e.front != front || !e.appliesTo(pageIndex)) continue;
      final r = e.fullPage ? ui.Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight) : e.rect;
      g.saveContext();
      g.setGraphicState(PdfGraphicState(opacity: e.opacity.clamp(0.0, 1.0)));
      final m = vm.Matrix4.translationValues(r.center.dx, h - r.center.dy, 0)
        ..rotateZ(-e.rotation * math.pi / 180);
      g.setTransform(m);
      if (e.kind == ElementKind.image) {
        final img = e.assetId == null ? null : _image(doc, assets, e.assetId!);
        final px = e.assetId == null ? null : d.images[e.assetId];
        if (img != null) {
          if (e.fullPage && px != null) {
            // recadrage centré, sans déformation (même règle que l'aperçu)
            final sa = px.width / px.height, da = r.width / r.height;
            double w = r.width, hh = r.height;
            if (sa > da) {
              hh = r.height;
              w = hh * sa;
            } else {
              w = r.width;
              hh = w / sa;
            }
            g.drawRect(-r.width / 2, -r.height / 2, r.width, r.height);
            g.clipPath();
            g.drawImage(img, -w / 2, -hh / 2, w, hh);
          } else {
            g.drawImage(img, -r.width / 2, -r.height / 2, r.width, r.height);
          }
        }
      } else if (e.text.isNotEmpty) {
        final st = CharStyle(bold: true, size: e.fontSize, color: e.colorValue);
        final tp = fp.TextPainter(
          text: fp.TextSpan(
              text: e.text,
              style: fp.TextStyle(fontFamily: kDefaultFont, fontSize: e.fontSize, fontWeight: fp.FontWeight.w700)),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        final baseline = tp.computeDistanceToActualBaseline(ui.TextBaseline.alphabetic);
        g.setFillColor(PdfColor.fromInt(e.colorValue | 0xFF000000));
        g.drawString(await _font(doc, st.copyWith(font: kDefaultFont)), e.fontSize, e.text,
            -tp.width / 2, tp.height / 2 - baseline);
      }
      g.restoreContext();
    }
  }

  Future<void> _ops(PdfDocument doc, PdfGraphics g, List<DecorOp> ops, PageDecor d,
      Map<String, Uint8List> assets, double h) async {
    for (final op in ops) {
      switch (op) {
        case TextOp():
          final st = CharStyle(bold: op.bold, size: op.size, color: op.colorValue);
          final m = measureText(op.text, op.size, bold: op.bold);
          g.setFillColor(PdfColor.fromInt(op.colorValue));
          g.drawString(await _font(doc, st), op.size, op.text, op.left, h - (op.top + m.baseline));
        case RectOp():
          g
            ..setFillColor(PdfColor.fromInt(op.colorValue))
            ..drawRect(op.rect.left, h - op.rect.bottom, op.rect.width, op.rect.height)
            ..fillPath();
        case LineOp():
          g
            ..setStrokeColor(PdfColor.fromInt(op.colorValue))
            ..setLineWidth(op.width)
            ..moveTo(op.a.dx, h - op.a.dy)
            ..lineTo(op.b.dx, h - op.b.dy)
            ..strokePath();
        case ImageOp():
          final img = _image(doc, assets, op.assetId);
          if (img != null) g.drawImage(img, op.rect.left, h - op.rect.bottom, op.rect.width, op.rect.height);
      }
    }
  }
}
