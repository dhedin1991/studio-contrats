import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show Color;

import '../editor/decor.dart';
import '../editor/page_preview.dart';
import '../editor/paper_theme.dart';
import '../engine/layout.dart';
import '../engine/model.dart';

/// Image PNG d'une page, dessinée exactement comme l'aperçu à l'écran (sans cadre de sélection).
/// Sert à l'aperçu avant exportation et aux contrôles de fidélité.
Future<Uint8List> renderPagePng(LayoutResult layout, DocModel model, Map<String, ui.Image> images, int pageIndex,
    {double scale = 1.5, bool darkPaper = false}) async {
  final s = layout.setup;
  final w = (s.pageWidth * scale).round(), h = (s.pageHeight * scale).round();
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = paperBackground(dark: darkPaper));
  PagePainter(
    items: layout.pages[pageIndex],
    setup: s,
    pageIndex: pageIndex,
    pageCount: layout.pageCount,
    scale: scale,
    darkPaper: darkPaper,
    decor: PageDecor.of(model.resolved(), images),
  ).paint(canvas, ui.Size(w.toDouble(), h.toDouble()));
  final img = await rec.endRecording().toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}
