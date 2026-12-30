import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:xml/xml.dart';

Paragraph cpara(String text, {int cols = 2}) =>
    Paragraph(runs: [TextRun(text, const CharStyle())], columns: cols);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final long = List.filled(40, 'Lorem ipsum dolor sit amet consectetur').join(' ');

  test('colonnes : le texte occupe deux colonnes équilibrées, sans sortir de la page', () {
    final m = DocModel(blocks: [cpara(long), cpara(long)]);
    final l = paginate(m);
    final texts = l.pages.expand((p) => p).whereType<PlacedText>().toList();
    final xs = texts.map((t) => t.rect.left.round()).toSet().toList()..sort();
    expect(xs.length, 2);
    for (final t in texts) {
      expect(t.rect.right, lessThanOrEqualTo(m.setup.pageWidth - m.setup.marginRight + 0.5));
      expect(t.rect.bottom, lessThanOrEqualTo(m.setup.pageHeight - m.setup.marginBottom + 0.5));
    }
    double bottomOf(int x) => texts.where((t) => t.rect.left.round() == x).map((t) => t.rect.bottom).reduce((a, b) => a > b ? a : b);
    expect((bottomOf(xs[0]) - bottomOf(xs[1])).abs(), lessThan(40));
  });

  test('colonnes : tout le texte est conservé, à trois colonnes aussi', () {
    final m = DocModel(blocks: [cpara(long, cols: 3)]);
    final l = paginate(m);
    final joined = l.pages.expand((p) => p).whereType<PlacedText>().map((t) => t.text).join('');
    expect(joined.replaceAll(RegExp(r'\s'), ''), long.replaceAll(RegExp(r'\s'), ''));
    final xs = l.pages.expand((p) => p).whereType<PlacedText>().map((t) => t.rect.left.round()).toSet();
    expect(xs.length, 3);
  });

  test('colonnes : un document long continue sur la page suivante', () {
    final m = DocModel(blocks: [for (var i = 0; i < 12; i++) cpara(long)]);
    expect(paginate(m).pageCount, greaterThan(1));
  });

  test('colonnes : le nombre de colonnes est conservé à l’enregistrement', () {
    final back = DocModel.fromJsonString(DocModel(blocks: [cpara('x', cols: 3)]).toJsonString());
    expect((back.blocks.first as Paragraph).columns, 3);
    expect(Paragraph().toJson().containsKey('cl'), isFalse);
  });

  test('Word : une zone en colonnes ouvre et ferme une section, document bien formé', () async {
    final m = DocModel(blocks: [cpara('Titre', cols: 1), cpara(long), cpara(long), cpara('Fin', cols: 1)]);
    final bytes = await DocxExporter().build(m, const {});
    final xml = utf8.decode(ZipDecoder().decodeBytes(bytes).findFile('word/document.xml')!.content as List<int>);
    XmlDocument.parse(xml);
    expect(RegExp('<w:sectPr>').allMatches(xml).length, 3);
    expect(xml, contains('<w:cols w:num="2" w:space="480"/>'));
    expect(RegExp('<w:type w:val="continuous"/>').allMatches(xml).length, 2);
    expect(RegExp('<w:headerReference').allMatches(xml).length, 1);
  });

  test('Word : sans colonnes, une seule section comme avant', () async {
    final bytes = await DocxExporter().build(DocModel(blocks: [cpara('Bonjour', cols: 1)]), const {});
    final xml = utf8.decode(ZipDecoder().decodeBytes(bytes).findFile('word/document.xml')!.content as List<int>);
    expect(RegExp('<w:sectPr>').allMatches(xml).length, 1);
    expect(xml, isNot(contains('<w:cols')));
  });
}
