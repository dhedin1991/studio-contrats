import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/docx_import.dart';
import 'package:studio_contrats/export/pdf_export.dart';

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

  test('Importation : texte brut, formats refusés avec un message clair', () {
    final r = importFile('contrat.txt', Uint8List.fromList('# Titre\n\nUne ligne.\nAutre ligne.'.codeUnits));
    expect(r.model.blocks.length, 3);
    expect((r.model.blocks.first as Paragraph).preset, ParaPreset.heading1);
    expect(() => importFile('x.doc', Uint8List(0)), throwsA(isA<ImportException>()));
    expect(() => importFile('x.docx', Uint8List.fromList([1, 2, 3])), throwsA(isA<ImportException>()));
    expect(() => importFile('x.xyz', Uint8List(0)), throwsA(isA<ImportException>()));
  });

  test('PDF : le texte d’un PDF de l’application est récupéré dans un document modifiable', () async {
    final bytes = await PdfExporter().build(_model(), const <String, Uint8List>{});
    final r = importFile('contrat.pdf', bytes);
    final all = r.model.blocks.whereType<Paragraph>().map((p) => p.text).join(' ');
    expect(all, contains('CONTRAT DE PRESTATION'));
    expect(all, contains('prestataire'));
    expect(all, contains('Cotonou'));
    expect(() => importFile('vide.pdf', Uint8List.fromList([1, 2, 3])), throwsA(isA<ImportException>()));
  });
}
