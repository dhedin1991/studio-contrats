import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/quality.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/export/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Plages de pages : saisies valides et invalides', () {
    expect(parsePageRange('', 5), {0, 1, 2, 3, 4});
    expect(parsePageRange('Toutes', 3), {0, 1, 2});
    expect(parsePageRange('1-3, 5', 5), {0, 1, 2, 4});
    expect(parsePageRange('2', 5), {1});
    expect(parsePageRange('0', 5), isNull);
    expect(parsePageRange('4-2', 5), isNull);
    expect(parsePageRange('1-9', 5), isNull);
    expect(parsePageRange('abc', 5), isNull);
  });

  test('Nom de fichier sûr', () {
    expect(safeFileName('Contrat: prêt / n°1?', 'pdf'), 'Contrat prêt n 1.pdf');
    expect(safeFileName('  ', 'docx'), 'Document.docx');
  });

  DocElement img(String id, double x, double y, double w, double h, {bool front = true, double rot = 0}) =>
      DocElement(id: id, kind: ElementKind.image, assetId: id, name: id, x: x, y: y, w: w, h: h, front: front, rotation: rot);

  test('Contrôle qualité : champs manquants, image hors page, signature en haut, chevauchement', () {
    final m = buildTemplate(templateById('prestation')!);
    m.elements
      ..add(img('hors', 500, 100, 200, 100)) // dépasse à droite
      ..add(img('sig', 100, 40, 120, 60)) // signature tout en haut
      ..add(img('a', 100, 600, 100, 100))
      ..add(img('b', 120, 610, 100, 100)); // recouvre a
    final l = paginate(m);
    final issues = checkQuality(m, l, signatureIds: {'sig'});
    final titles = issues.map((i) => i.title).toList();
    expect(titles, contains('Informations manquantes'));
    expect(titles, contains('Image qui dépasse de la page'));
    expect(titles, contains('Signature mal placée'));
    expect(titles, contains('Éléments qui se chevauchent'));
    // un document propre n'a pas d'avertissement graphique
    final clean = buildTemplate(templateById('prestation')!);
    clean.fields.addAll({for (final k in clean.fieldKeys) k: 'x'});
    final ci = checkQuality(clean, paginate(clean));
    expect(ci.where((i) => i.level == QcLevel.warning), isEmpty);
  });

  test('Le contrôle qualité ne modifie jamais le document', () {
    final m = buildTemplate(templateById('prestation')!);
    m.elements.add(img('hors', 900, 900, 200, 100));
    final before = m.toJsonString();
    checkQuality(m, paginate(m));
    expect(m.toJsonString(), before);
  });

  test('Word : le décor du design est exporté sous forme de formes, document bien formé', () async {
    final m = buildTemplate(templateById('prestation')!, designId: 'prestige', paletteId: 'bordeaux');
    final bytes = await DocxExporter().build(m, const {});
    final zip = ZipDecoder().decodeBytes(bytes);
    final h = utf8.decode(zip.findFile('word/header1.xml')!.content as List<int>);
    expect(RegExp('<wps:wsp>').allMatches(h).length, greaterThanOrEqualTo(8));
    expect(h, contains('5C1A2B')); // bordeaux
    for (final f in ['word/document.xml', 'word/header1.xml', 'word/header2.xml']) {
      // le XML doit être bien formé
      final xml = utf8.decode(zip.findFile(f)!.content as List<int>);
      expect(() => XmlDocument.parse(xml), returnsNormally, reason: f);
    }
  });
}
