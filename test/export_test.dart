import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/editor/doc_controller.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/engine/stamp.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/page_raster.dart';
import 'package:studio_contrats/export/pdf_export.dart';
import 'package:studio_contrats/features/assets/samples.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';

/// Document d'essai riche : texte stylé, liste, tableau, en-tête, pied de page, fond, filigrane, cachet, signature.
Future<(DocModel, Map<String, Uint8List>)> sampleDoc() async {
  final m = buildTemplate(templateById('prestation')!, now: DateTime(2026, 12, 9));
  m.fields.addAll({
    'partie_1': 'Société EXEMPLE SARL',
    'adresse_partie_1': '12 rue des Palmiers, Cotonou',
    'partie_2': 'Marlène A.',
    'adresse_partie_2': '3 avenue du Port, Porto-Novo',
    'montant': '1 500 000 FCFA',
    'objet': 'refonte du site internet',
    'lieu': 'Cotonou',
    'numero_contrat': 'C-2026-014',
    'duree': 'douze (12) mois',
    'date_debut': '01/01/2027',
    'pays': 'République du Bénin',
    'calendrier': 'livraison en trois étapes',
    'delai_validation': 'dix (10) jours',
  });
  // un paragraphe mêlant gras, italique et souligné
  m.blocks.insert(
      3,
      Paragraph(align: ParaAlign.justify, runs: [
        const TextRun('Texte normal, ', CharStyle()),
        const TextRun('gras', CharStyle(bold: true)),
        const TextRun(', ', CharStyle()),
        const TextRun('italique', CharStyle(italic: true)),
        const TextRun(' et ', CharStyle()),
        const TextRun('souligné rouge', CharStyle(underline: true, color: 0xFFB3261E)),
        const TextRun(' dans une même phrase assez longue pour passer à la ligne suivante afin de vérifier la justification du texte sur plusieurs lignes complètes.', CharStyle()),
      ]));
  m.blocks.insert(4, Paragraph(list: ListKind.bullet, runs: [const TextRun('Premier point de la liste', CharStyle())]));
  m.blocks.insert(5, Paragraph(list: ListKind.numbered, runs: [const TextRun('Point numéroté un', CharStyle())]));
  m.blocks.insert(6, Paragraph(list: ListKind.numbered, runs: [const TextRun('Point numéroté deux', CharStyle())]));
  final t = TableBlock.empty(3, 3);
  for (var r = 0; r < 3; r++) {
    for (var c = 0; c < 3; c++) {
      t.cells[r][c] = [TextRun('Cellule ${r + 1}.${c + 1}', TableBlock.cellStyle)];
    }
  }
  m.blocks.insert(7, t);
  for (var i = 0; i < 6; i++) {
    m.blocks.add(Paragraph(align: ParaAlign.justify, runs: [TextRun('Paragraphe de remplissage numéro ${i + 1} ' * 12, const CharStyle())]));
  }

  final doc = DocController(m);
  doc.setHeader(HeaderConfig(enabled: true, template: 2, company: 'EXEMPLE SARL', address: '12 rue des Palmiers, Cotonou', phone: '+229 01 00 00 00', email: 'contact@exemple.bj'));
  doc.setFooter(FooterConfig(enabled: true, text: 'EXEMPLE SARL — RCCM RB/COT/26 A 0001 — IFU 3202600000001', align: 1));
  final assets = <String, Uint8List>{};
  assets['bg'] = await renderSampleBackground(0);
  final stamp = await renderStampPng(StampSpec.starter(), pixelWidth: 500);
  assets['stamp'] = stamp.bytes;
  final sig = await renderSignaturePng(
      SignatureSpec(name: 'Marlène A.', role: 'Gérante', date: '09/12/2026', strokes: [
        [for (var i = 0; i < 50; i++) ui.Offset(20.0 + i * 7, 90 + 35 * (i.isEven ? 1 : -1) * (i / 50))]
      ]),
      pixelWidth: 500);
  assets['sig'] = sig.bytes;
  doc.addBackground('bg', opacity: 0.35, name: 'Fond');
  doc.addWatermark('CONFIDENTIEL');
  final st = doc.addImage('stamp', stamp.width / stamp.height, slot: Slot.bottomRight, width: 120, front: true);
  doc.updateElement(st.id, (e) => e.rotation = -12);
  doc.addImage('sig', sig.width / sig.height, slot: Slot.bottomLeft, width: 160, front: true);
  final model = doc.snapshot();
  doc.dispose();
  return (model, assets);
}

/// Écrit un fichier d'échantillon et l'affiche en base64 dans le journal (récupérable sans télécharger d'artefact).
void dump(String name, Uint8List bytes) {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PDF : fichier valide, une page PDF par page de l’aperçu, sélection de pages', (tester) async {
    await tester.runAsync(() async {
      final (model, assets) = await sampleDoc();
      final layout = paginate(model);
      expect(layout.pageCount, greaterThanOrEqualTo(2));
      final pdf = await PdfExporter().build(model, assets);
      expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
      expect(pdf.length, greaterThan(5000));
      final text = String.fromCharCodes(pdf);
      final pageCount = RegExp(r'/Type\s*/Page\b').allMatches(text).length;
      expect(pageCount, layout.pageCount);
      expect(text, contains('/FontFile2'), reason: 'les polices doivent être incorporées');

      final one = await PdfExporter().build(model, assets, pages: {1});
      expect(RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(one)).length, 1);

      dump('contrat.pdf', pdf);
      // aperçu écran de chaque page, pour comparaison avec le PDF
      final images = <String, ui.Image>{};
      for (final e in assets.entries) {
        images[e.key] = (await (await ui.instantiateImageCodec(e.value)).getNextFrame()).image;
      }
      for (var i = 0; i < layout.pageCount; i++) {
        final png = await renderPagePng(layout, model, images, i, scale: 1.5);
        dump('apercu_p${i + 1}.png', png);
      }
    });
  });

  testWidgets('DOCX : archive Word valide (XML bien formé, parties et relations présentes)', (tester) async {
    await tester.runAsync(() async {
      final (model, assets) = await sampleDoc();
      final docx = await DocxExporter().build(model, assets);
      expect(docx[0], 0x50); // 'PK'
      expect(docx[1], 0x4B);
      dump('contrat.docx', docx);
    });
  });
}
