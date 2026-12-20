import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:printing/printing.dart';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../engine/model.dart';
import 'docx_import.dart';

/// Importe le texte d'un PDF pour le rendre modifiable.
///
/// Un PDF ne contient pas de vrais paragraphes : le texte est reconstitué ligne par
/// ligne (paragraphes, titres, listes, centrage). Les images, cadres et cachets du PDF
/// ne sont pas repris. Un PDF scanné (une photo de page) n'a pas de texte : il ne peut
/// pas être importé sans reconnaissance de caractères.
/// Désactivé uniquement par les tests automatiques (pas de moteur d'image de page).
bool pdfGraphicsEnabled = true;

Future<ImportResult> importPdf(Uint8List bytes) async {
  PdfDocument? pdf;
  try {
    pdf = PdfDocument(inputBytes: bytes);
  } catch (_) {
    throw ImportException('Ce PDF est illisible ou protégé par un mot de passe.');
  }
  try {
    final extractor = PdfTextExtractor(pdf);
    final lines = extractor.extractTextLines();
    final textLines = <TextLine>[
      for (final l in lines)
        if (l.text.trim().isNotEmpty) l
    ];
    if (textLines.isEmpty) {
      throw ImportException('Ce PDF ne contient pas de texte : c’est probablement un document scanné (une photo). Il ne peut pas être modifié tel quel. Demandez la version Word du contrat ou recopiez son texte.');
    }
    final blocks = <Block>[];
    final pageCount = pdf.pages.count;

    // Images, logos, cachets et signatures : repérés sur l'image de chaque page,
    // hors des zones de texte, puis découpés pour devenir des éléments libres.
    final images = <ImportedImage>[];
    var graphicsOk = pdfGraphicsEnabled;
    final removed = <TextLine>{};
    try {
      if (!pdfGraphicsEnabled) throw StateError('désactivé');
      final targetW = DocModel().setup.pageWidth, targetH = DocModel().setup.pageHeight;
      var pageIndex = -1;
      await for (final r in Printing.raster(bytes, dpi: 110).timeout(const Duration(seconds: 25))) {
        pageIndex++;
        if (pageIndex >= pageCount || images.length >= 40) break;
        final size = pdf.pages[pageIndex].getClientSize();
        final scale = r.width / size.width;
        final pageLines = [for (final l in textLines) if (l.pageIndex == pageIndex) l];
        final textRects = [for (final l in pageLines) ui.Rect.fromLTRB(l.bounds.left * scale, l.bounds.top * scale, l.bounds.right * scale, l.bounds.bottom * scale)];
        final blobs = detectGraphics(r.pixels, r.width, r.height, scale, textRects);
        for (final b in blobs.take(12)) {
          final inside = [
            for (var i = 0; i < pageLines.length; i++)
              if (b.contains(textRects[i].center)) pageLines[i]
          ];
          if (inside.length >= 4 || (inside.length >= 2 && b.width > r.width * 0.6)) continue; // tableau ou bloc de texte
          final png = await cropToPng(r.pixels, r.width, r.height, b);
          if (png == null) continue;
          final fx = targetW / size.width, fy = targetH / size.height;
          images.add(ImportedImage(
            bytes: png,
            name: 'Image PDF ${images.length + 1}',
            x: b.left / scale * fx,
            y: b.top / scale * fy,
            w: b.width / scale * fx,
            h: b.height / scale * fy,
            page: pageIndex,
          ));
          removed.addAll(inside);
        }
      }
    } catch (_) {
      graphicsOk = false;
      images.clear();
      removed.clear();
    }
    textLines.removeWhere(removed.contains);

    final bullet = RegExp(r'^\s*([-•–▪●■◦*]|\d{1,2}[.)])\s+');
    final article = RegExp(r'^(article|chapitre|titre|section)\s+[\dIVXLC]+', caseSensitive: false);

    Paragraph? cur;
    TextLine? prev;
    double bodySize = 11;
    // taille de texte courante la plus fréquente
    final sizes = <int, int>{};
    for (final l in textLines) {
      sizes.update(l.fontSize.round(), (v) => v + l.text.length, ifAbsent: () => l.text.length);
    }
    if (sizes.isNotEmpty) bodySize = (sizes.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key.toDouble();

    bool isBold(TextLine l) => l.fontName.toLowerCase().contains('bold');

    void flush() {
      if (cur != null && cur!.text.trim().isNotEmpty) blocks.add(cur!);
      cur = null;
    }

    for (final l in textLines) {
      final t = l.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final size = l.fontSize.clamp(7, 60).toDouble();
      final pageW = pdf.pages[l.pageIndex.clamp(0, pageCount - 1)].getClientSize().width;
      final centered = (((l.bounds.left + l.bounds.right) / 2) - pageW / 2).abs() < pageW * 0.04 && l.bounds.width < pageW * 0.7;
      final big = size >= bodySize + 3;
      final shortBold = isBold(l) && t.length < 90 && (article.hasMatch(t) || t == t.toUpperCase() || centered);
      final isHeading = big || shortBold;
      final isBullet = bullet.hasMatch(t);
      final newPage = prev != null && l.pageIndex != prev.pageIndex;
      final gap = prev == null || newPage ? 999.0 : l.bounds.top - prev.bounds.bottom;
      final startsNew = prev == null ||
          isHeading ||
          isBullet ||
          cur == null ||
          cur!.preset != ParaPreset.normal ||
          gap > size * 0.9 ||
          (RegExp(r'[.:;!?»)]$').hasMatch(prev.text.trim()) && RegExp(r'^[A-ZÀ-Ý«"]').hasMatch(t) && l.bounds.left > prev.bounds.left + 6);
      if (startsNew) {
        flush();
        final p = Paragraph(runs: [], spaceAfter: 6);
        if (centered) p.align = ParaAlign.center;
        if (isBullet) {
          p.list = ListKind.bullet;
        }
        cur = p;
        cur!.runs.add(TextRun(isBullet ? t.replaceFirst(bullet, '') : t,
            CharStyle(size: isHeading ? size.clamp(12, 28).toDouble() : bodySize.clamp(9, 14).toDouble(), bold: isBold(l))));
        if (isHeading) {
          cur!.applyPreset(big && size >= bodySize + 7 ? ParaPreset.title : (size >= bodySize + 3 ? ParaPreset.heading1 : ParaPreset.heading2));
        }
      } else {
        final last = cur!.runs.last;
        cur!.runs.add(TextRun(' $t', last.style));
      }
      prev = l;
    }
    flush();
    if (blocks.isEmpty) blocks.add(Paragraph());
    final model = DocModel(blocks: blocks);
    return ImportResult(model, images: images, warnings: [
      'PDF importé : texte modifiable, relisez les paragraphes.',
      if (images.isNotEmpty) '${images.length} image(s), logo(s), cachet(s) ou signature(s) repérés et rendus déplaçables : vérifiez leur découpe.',
      if (!graphicsOk) 'Les images et signatures du PDF n’ont pas pu être extraites sur cet appareil : réinsérez-les avec le panneau Calques.',
    ]);
  } finally {
    pdf.dispose();
  }
}


/// Repère les zones graphiques d'une page (hors texte) sur son image RGBA.
/// [textRects] : zones de texte en pixels ; résultat : rectangles en pixels.
List<ui.Rect> detectGraphics(Uint8List rgba, int w, int h, double scale, List<ui.Rect> textRects) {
  const cell = 6;
  final gw = (w / cell).ceil(), gh = (h / cell).ceil();
  final mask = Uint8List(w * h);
  for (final r in textRects) {
    final x0 = (r.left - 3).floor().clamp(0, w), x1 = (r.right + 3).ceil().clamp(0, w);
    final y0 = (r.top - 3).floor().clamp(0, h), y1 = (r.bottom + 3).ceil().clamp(0, h);
    for (var y = y0; y < y1; y++) {
      mask.fillRange(y * w + x0, y * w + x1, 1);
    }
  }
  final marked = Uint8List(gw * gh);
  final counts = Uint16List(gw * gh);
  for (var y = 0; y < h; y += 2) {
    for (var x = 0; x < w; x += 2) {
      final i = y * w + x;
      if (mask[i] == 1) continue;
      final o = i * 4;
      final a = rgba[o + 3];
      if (a < 40) continue;
      final luma = (rgba[o] * 299 + rgba[o + 1] * 587 + rgba[o + 2] * 114) ~/ 1000;
      if (luma < 235) {
        final c = (y ~/ cell) * gw + (x ~/ cell);
        marked[c] = 1;
        if (counts[c] < 65535) counts[c]++;
      }
    }
  }
  // dilatation de 2 cellules : rapproche les traits d'une même signature ou d'un même cachet
  final grown = Uint8List(gw * gh);
  for (var gy = 0; gy < gh; gy++) {
    for (var gx = 0; gx < gw; gx++) {
      if (marked[gy * gw + gx] == 0) continue;
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          final nx = gx + dx, ny = gy + dy;
          if (nx >= 0 && ny >= 0 && nx < gw && ny < gh) grown[ny * gw + nx] = 1;
        }
      }
    }
  }
  final seen = Uint8List(gw * gh);
  final out = <ui.Rect>[];
  final pageArea = w * h.toDouble();
  for (var start = 0; start < gw * gh; start++) {
    if (grown[start] == 0 || seen[start] == 1) continue;
    final q = Queue<int>()..add(start);
    seen[start] = 1;
    var minX = gw, minY = gh, maxX = -1, maxY = -1, pixels = 0;
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      final cx = c % gw, cy = c ~/ gw;
      if (marked[c] == 1) {
        if (cx < minX) minX = cx;
        if (cy < minY) minY = cy;
        if (cx > maxX) maxX = cx;
        if (cy > maxY) maxY = cy;
        pixels += counts[c];
      }
      for (final n in [if (cx > 0) c - 1, if (cx < gw - 1) c + 1, if (cy > 0) c - gw, if (cy < gh - 1) c + gw]) {
        if (grown[n] == 1 && seen[n] == 0) {
          seen[n] = 1;
          q.add(n);
        }
      }
    }
    if (maxX < 0 || pixels < 25) continue;
    final rect = ui.Rect.fromLTRB(minX * cell.toDouble(), minY * cell.toDouble(), (maxX + 1) * cell.toDouble(), (maxY + 1) * cell.toDouble());
    final wpt = rect.width / scale, hpt = rect.height / scale;
    if (wpt < 14 || hpt < 14) continue; // simples filets ou points
    if (rect.width * rect.height > pageArea * 0.7) continue; // cadre de page ou fond
    if (rect.width > w * 0.9 && rect.height > h * 0.9) continue;
    out.add(ui.Rect.fromLTRB(rect.left.clamp(0, w.toDouble()), rect.top.clamp(0, h.toDouble()), rect.right.clamp(0, w.toDouble()), rect.bottom.clamp(0, h.toDouble())));
  }
  out.sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
  return out;
}

/// Découpe une zone de l'image RGBA en PNG ; le blanc devient transparent.
Future<Uint8List?> cropToPng(Uint8List rgba, int w, int h, ui.Rect r) async {
  final x0 = r.left.floor().clamp(0, w - 1), y0 = r.top.floor().clamp(0, h - 1);
  final cw = (r.right.ceil().clamp(x0 + 1, w) - x0), ch = (r.bottom.ceil().clamp(y0 + 1, h) - y0);
  final out = Uint8List(cw * ch * 4);
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      final s = ((y0 + y) * w + (x0 + x)) * 4, d = (y * cw + x) * 4;
      final luma = (rgba[s] * 299 + rgba[s + 1] * 587 + rgba[s + 2] * 114) ~/ 1000;
      out[d] = rgba[s];
      out[d + 1] = rgba[s + 1];
      out[d + 2] = rgba[s + 2];
      out[d + 3] = luma > 238 ? 0 : rgba[s + 3];
    }
  }
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(out, cw, ch, ui.PixelFormat.rgba8888, c.complete);
  final img = await c.future;
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data?.buffer.asUint8List();
}
