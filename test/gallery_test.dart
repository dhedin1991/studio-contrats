import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/design.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/engine/signature_presets.dart';
import 'package:studio_contrats/engine/stamp_presets.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/export/page_raster.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';

void dumpFile(String name, Uint8List bytes) {
  Directory('test_out').createSync(recursive: true);
  File('test_out/$name').writeAsBytesSync(bytes);
  final b64 = base64Encode(bytes);
  const n = 3000;
  final parts = (b64.length / n).ceil();
  for (var i = 0; i < parts; i++) {
    // ignore: avoid_print
    print('@@FILE $name $i $parts ${b64.substring(i * n, (i + 1) * n > b64.length ? b64.length : (i + 1) * n)}');
  }
}

Future<void> loadFonts() async {
  const files = {
    'Carlito': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Caladea': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LiberationSans': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LiberationSerif': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
  };
  for (final e in files.entries) {
    final loader = FontLoader(e.key);
    for (final s in e.value) {
      loader.addFont(rootBundle.load('assets/fonts/${e.key}-$s.ttf'));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Galerie : chaque design, avec de vraies polices', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      final t = templateById('pret-interets')!;
      for (final d in ['prestige', 'institution', 'moderne', 'classique', 'elegance', 'notarial', 'corporate', 'horizon', 'aurore', 'ardoise', 'geometrique', 'minimal']) {
        final m = buildTemplate(t, designId: d, paletteId: d == 'prestige' ? 'marine' : kPalettes[d.length % kPalettes.length].id, withHeader: true, now: DateTime(2026, 12, 10));
        m.header
          ..enabled = true
          ..company = 'MARLÈNE & ASSOCIÉS'
          ..address = '12 rue des Palmiers, Cotonou'
          ..phone = '+229 01 00 00 00'
          ..email = 'contact@exemple.bj'
          ..template = const {'prestige', 'elegance', 'classique', 'notarial'}.contains(d) ? 1 : 0;
        m.fields.addAll({
          'partie_1': 'Marlène A.',
          'partie_2': 'Société EXEMPLE SARL',
          'adresse_partie_1': '3 avenue du Port, Porto-Novo',
          'adresse_partie_2': '12 rue des Palmiers, Cotonou',
          'montant': '500 000 FCFA',
          'lieu': 'Cotonou',
          'numero_contrat': '2026-014',
        });
        final layout = paginate(m);
        final png = await renderPagePng(layout, m, const {}, 0, scale: 1.0);
        dumpFile('design_$d.png', png);
        if (d == 'prestige') {
          final last = await renderPagePng(layout, m, const {}, layout.pageCount - 1, scale: 1.0);
          dumpFile('design_prestige_derniere.png', last);
        }
      }
    });
  });

  testWidgets('Galerie : modèles de cachets et de signatures', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      const cell = 230.0;
      const cols = 4;
      final rows = (kStampPresets.length / cols).ceil();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(Rect.fromLTWH(0, 0, cols * cell, rows * cell), Paint()..color = Colors.white);
      for (var i = 0; i < kStampPresets.length; i++) {
        final s = kStampPresets[i].build();
        final box = s.boxSize;
        final w = cell - 30, h = w * box.h / box.w;
        c.save();
        c.translate((i % cols) * cell + 15, (i ~/ cols) * cell + (cell - h) / 2 - 8);
        StampPainter(s).paint(c, Size(w, h));
        c.restore();
      }
      var img = await rec.endRecording().toImage((cols * cell).round(), (rows * cell).round());
      dumpFile('cachets.png', (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      img.dispose();

      const sc = 3;
      final rec2 = ui.PictureRecorder();
      final c2 = Canvas(rec2);
      const cw = 330.0, ch = 220.0;
      final rows2 = (kSignaturePresets.length / sc).ceil();
      c2.drawRect(Rect.fromLTWH(0, 0, sc * cw, rows2 * ch), Paint()..color = Colors.white);
      for (var i = 0; i < kSignaturePresets.length; i++) {
        final s = SignatureSpec(name: 'Nom Prénom', role: 'Directeur général', date: '10/12/2026', strokes: [
          [for (var k = 0; k <= 30; k++) Offset(40 + k * 10.0, 80 + 40 * (k.isEven ? 1 : -1) * (1 - k / 40))]
        ]);
        kSignaturePresets[i].applyTo(s);
        final w = cw - 40, h = w * s.totalHeight / SignatureSpec.areaW;
        c2.save();
        c2.translate((i % sc) * cw + 20, (i ~/ sc) * ch + 12);
        SignaturePainter(s).paint(c2, Size(w, h));
        c2.restore();
      }
      img = await rec2.endRecording().toImage((sc * cw).round(), (rows2 * ch).round());
      dumpFile('signatures.png', (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      img.dispose();
    });
  });
}
