import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Arrière-plans d'exemple générés par le logiciel (aucun droit d'auteur),
/// pour essayer les arrière-plans sans importer d'image.
const kSampleBackgrounds = [
  'Cadre doré',
  'Dégradé bleu pâle',
  'Guilloché discret',
  'Bandeau marine',
  'Coins ornés',
  'Quadrillage léger',
  'Diagonales douces',
];

const _w = 744, _h = 1052; // proportions A4

Future<Uint8List> renderSampleBackground(int index) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, Rect.fromLTWH(0, 0, _w.toDouble(), _h.toDouble()));
  const full = Rect.fromLTWH(0, 0, 744, 1052);
  c.drawRect(full, Paint()..color = Colors.white);
  final gold = const Color(0xFFB08D3C);
  final navy = const Color(0xFF14283F);
  Paint line(Color col, double w, {double a = 1}) => Paint()
    ..color = col.withValues(alpha: a)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;
  switch (index) {
    case 0:
      c.drawRect(full.deflate(24), line(gold, 4));
      c.drawRect(full.deflate(36), line(gold, 1.2));
    case 1:
      c.drawRect(
          full,
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, const Offset(0, 1052), [Colors.white, const Color(0xFFDCE8F7)]));
    case 2:
      c.drawRect(full.deflate(28), line(navy, 1.5, a: 0.5));
      for (var r = 40.0; r < 330; r += 14) {
        c.drawCircle(const Offset(372, 526), r, line(navy, 0.8, a: 0.09));
      }
    case 3:
      c.drawRect(const Rect.fromLTWH(0, 0, 744, 70), Paint()..color = navy);
      c.drawRect(const Rect.fromLTWH(0, 70, 744, 4), Paint()..color = gold);
      c.drawRect(const Rect.fromLTWH(0, 1030, 744, 22), Paint()..color = navy);
    case 4:
      for (final corner in [
        [24.0, 24.0, 1.0, 1.0],
        [720.0, 24.0, -1.0, 1.0],
        [24.0, 1028.0, 1.0, -1.0],
        [720.0, 1028.0, -1.0, -1.0],
      ]) {
        final x = corner[0], y = corner[1], sx = corner[2], sy = corner[3];
        final p = Path()
          ..moveTo(x, y + 90 * sy)
          ..lineTo(x, y)
          ..lineTo(x + 90 * sx, y);
        c.drawPath(p, line(gold, 3));
        c.drawCircle(Offset(x + 14 * sx, y + 14 * sy), 4, Paint()..color = gold);
      }
    case 5:
      for (var x = 0.0; x <= 744; x += 31) {
        c.drawLine(Offset(x, 0), Offset(x, 1052), line(navy, 0.6, a: 0.08));
      }
      for (var y = 0.0; y <= 1052; y += 31) {
        c.drawLine(Offset(0, y), Offset(744, y), line(navy, 0.6, a: 0.08));
      }
    default:
      for (var d = -1052.0; d < 744; d += 26) {
        c.drawLine(Offset(d, 0), Offset(d + 1052, 1052), line(gold, 1.2, a: 0.14));
      }
  }
  final img = await rec.endRecording().toImage(_w, _h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}
