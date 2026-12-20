import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/docx_import.dart';
import 'package:studio_contrats/export/pdf_export.dart';
import 'package:studio_contrats/export/pdf_import.dart';

DocModel _model() {
  final title = Paragraph(runs: [const TextRun('CONTRAT DE PRESTATION', CharStyle())], align: ParaAlign.center)..applyPreset(ParaPreset.title);
  final h = Paragraph(runs: [const TextRun('Article 1 - Objet', CharStyle())])..applyPreset(ParaPreset.heading2);
  final t = TableBlock.empty(2, 2);
  t.cells[0][0] = [const TextRun('Désignation', TableBlock.cellStyle)];
  t.cells[1][1] = [const TextRun('1 500 000 FCFA', TableBlock.cellStyle)];
  return DocModel(blocks: [
    title,
    h,
    Paragraph(align: ParaAlign.justify, runs: [
      const TextRun('Le prestataire réalise ', CharStyle()),
      const TextRun('la mission', CharStyle(bold: true)),
      const TextRun(' convenue avec soin.', CharStyle()),
    ]),
    Paragraph(list: ListKind.bullet, runs: [const TextRun('Premier livrable', CharStyle())]),
    Paragraph(list: ListKind.numbered, runs: [const TextRun('Second livrable', CharStyle())]),
    t,
    PageBreakBlock(),
    Paragraph(runs: [const TextRun('Fait à Cotonou', CharStyle(italic: true))]),
  ])
    ..setup.marginLeft = 60;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DOCX : un export de l’application se réimporte avec son texte et sa mise en forme', () async {
    final bytes = await DocxExporter().build(_model(), const <String, Uint8List>{});
    final r = importDocx(bytes);
    final paras = r.model.blocks.whereType<Paragraph>().toList();
    expect(paras.first.text, 'CONTRAT DE PRESTATION');
    expect(paras.first.preset, ParaPreset.title);
    expect(paras.first.align, ParaAlign.center);
    expect(paras.any((p) => p.text == 'Article 1 - Objet' && p.preset == ParaPreset.heading2), isTrue);
    final mixed = paras.firstWhere((p) => p.text.startsWith('Le prestataire'));
    expect(mixed.runs.any((x) => x.style.bold && x.text.contains('la mission')), isTrue);
    expect(mixed.align, ParaAlign.justify);
    expect(paras.firstWhere((p) => p.text == 'Premier livrable').list, ListKind.bullet);
    expect(paras.firstWhere((p) => p.text == 'Second livrable').list, ListKind.numbered);
    final tb = r.model.blocks.whereType<TableBlock>().single;
    expect(tb.cells[1][1].map((x) => x.text).join(), '1 500 000 FCFA');
    expect(r.model.blocks.whereType<PageBreakBlock>().length, 1);
    expect(paras.last.text, 'Fait à Cotonou');
    expect(r.model.setup.marginLeft, closeTo(60, 1));
    // le document importé s'enregistre et se recharge
    final again = DocModel.fromJsonString(r.model.toJsonString());
    expect(again.blocks.length, r.model.blocks.length);
  });

  test('Importation : texte brut, formats refusés avec un message clair', () async {
    final r = await importFile('contrat.txt', Uint8List.fromList('# Titre\n\nUne ligne.\nAutre ligne.'.codeUnits));
    expect(r.model.blocks.length, 3);
    expect((r.model.blocks.first as Paragraph).preset, ParaPreset.heading1);
    await expectLater(importFile('x.doc', Uint8List(0)), throwsA(isA<ImportException>()));
    await expectLater(importFile('x.docx', Uint8List.fromList([1, 2, 3])), throwsA(isA<ImportException>()));
    await expectLater(importFile('x.xyz', Uint8List(0)), throwsA(isA<ImportException>()));
  });

  test('PDF : le texte d’un PDF de l’application est récupéré dans un document modifiable', () async {
    pdfGraphicsEnabled = false;
    final bytes = await PdfExporter().build(_model(), const <String, Uint8List>{});
    final r = await importFile('contrat.pdf', bytes);
    final all = r.model.blocks.whereType<Paragraph>().map((p) => p.text).join(' ');
    expect(all, contains('CONTRAT DE PRESTATION'));
    expect(all, contains('prestataire'));
    expect(all, contains('Cotonou'));
    await expectLater(importFile('vide.pdf', Uint8List.fromList([1, 2, 3])), throwsA(isA<ImportException>()));
  });

  test('DOCX : les images (logo, cachet, signature) sont reprises avec leur position et leur taille', () async {
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final m = _model();
    m.elements.add(DocElement(id: 'e1', kind: ElementKind.image, assetId: 'a1', name: 'Cachet', x: 300, y: 600, w: 90, h: 70, front: true));
    m.elements.add(DocElement(id: 'e2', kind: ElementKind.image, assetId: 'a1', name: 'Logo', x: 60, y: 30, w: 80, h: 40, front: true));
    final bytes = await DocxExporter().build(m, {'a1': Uint8List.fromList(png)});
    final r = importDocx(bytes);
    expect(r.images.length, greaterThanOrEqualTo(2));
    final stamp = r.images.firstWhere((i) => (i.w - 90).abs() < 1);
    expect(stamp.x, closeTo(300, 2));
    expect(stamp.y, closeTo(600, 2));
    expect(stamp.h, closeTo(70, 1));
    expect(stamp.bytes, isNotEmpty);
    expect(r.warnings.join(' '), contains('image'));
  });

  test('PDF : les zones graphiques (cachet, signature) sont repérées hors du texte', () {
    const w = 400, h = 500;
    final px = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 255);
    void fill(int x0, int y0, int x1, int y1) {
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          final o = (y * w + x) * 4;
          px[o] = 20;
          px[o + 1] = 30;
          px[o + 2] = 160;
        }
      }
    }

    fill(250, 380, 330, 450); // cachet
    fill(40, 40, 360, 52); // ligne de texte : exclue par la zone de texte
    fill(40, 200, 300, 202); // simple filet : ignoré
    final blobs = detectGraphics(px, w, h, 1.0, [const ui.Rect.fromLTRB(30, 30, 370, 62)]);
    expect(blobs.length, 1);
    expect(blobs.first.left, closeTo(250, 12));
    expect(blobs.first.top, closeTo(380, 12));
    expect(blobs.first.width, closeTo(80, 14));
  });
}
