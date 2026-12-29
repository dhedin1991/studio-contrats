import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/docx_import.dart';

TableBlock _table(int rows) {
  final t = TableBlock.empty(rows, 3);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < 3; c++) {
      t.cells[r][c] = [TextRun('L$r C$c', TableBlock.cellStyle)];
    }
  }
  return t;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('fonds de cellule : sauvegarde, copie et décalage avec les lignes et colonnes', () {
    final t = _table(4);
    t.setFill(1, 1, 0xFFFFF3CD);
    t.setRowFill(3, 0xFFDDF0E1);
    final back = TableBlock.fromJson(t.toJson());
    expect(back.fillAt(1, 1), 0xFFFFF3CD);
    expect(back.fillAt(3, 2), 0xFFDDF0E1);
    expect(back.fillAt(0, 0), isNull);
    t.addRow(1); // les lignes 1 et suivantes descendent
    expect(t.fillAt(2, 1), 0xFFFFF3CD);
    expect(t.fillAt(1, 1), isNull);
    expect(t.fillAt(4, 0), 0xFFDDF0E1);
    t.removeRow(1);
    expect(t.fillAt(1, 1), 0xFFFFF3CD);
    t.addColumn(0);
    expect(t.fillAt(1, 2), 0xFFFFF3CD);
    t.removeColumn(0);
    expect(t.fillAt(1, 1), 0xFFFFF3CD);
    t.removeRow(1); // la ligne colorée disparaît avec ses couleurs
    expect(t.fillAt(1, 1), isNull);
  });

  test('l’en-tête est grisé et répété en haut de chaque page', () {
    final t = _table(80)..headerRow = true;
    final layout = paginate(DocModel(blocks: [t]));
    expect(layout.pageCount, greaterThan(1));
    for (final page in layout.pages) {
      final tables = page.whereType<PlacedTable>().toList();
      expect(tables, isNotEmpty);
      final first = tables.first.cells.first;
      expect(first.runs.first.text, 'L0 C0', reason: 'chaque page commence par l’en-tête');
      expect(first.fill, TableBlock.headerFill);
    }
    // sans en-tête : pas de répétition
    final plain = paginate(DocModel(blocks: [_table(80)]));
    expect(plain.pages.last.whereType<PlacedTable>().first.cells.first.runs.first.text, isNot('L0 C0'));
  });

  test('Word : fonds de cellule et ligne d’en-tête répétée', () async {
    final t = _table(3)..headerRow = true;
    t.setFill(1, 0, 0xFFFBE0DC);
    final docx = await DocxExporter().build(DocModel(blocks: [t]), const {});
    final zip = ZipDecoder().decodeBytes(docx);
    final xml = utf8.decode(zip.findFile('word/document.xml')!.content as List<int>);
    expect(xml, contains('<w:tblHeader/>'));
    expect(xml, contains('w:fill="E4EAF2"'));
    expect(xml, contains('w:fill="FBE0DC"'));
  });

  test('largeur des colonnes : pourcentages valides, sauvegarde et retour à l’égalité', () {
    final t = _table(2);
    expect(t.widthPercents.map((x) => x.round()), [33, 33, 33]);
    expect(t.setWidthPercents([20, 30, 50]), isTrue);
    expect(t.fractions, [0.2, 0.3, 0.5]);
    expect(TableBlock.fromJson(t.toJson()).fractions, [0.2, 0.3, 0.5]);
    expect(t.setWidthPercents([20, 80]), isFalse, reason: 'mauvais nombre de colonnes');
    expect(t.setWidthPercents([1, 40, 59]), isFalse, reason: 'colonne trop étroite');
    expect(t.fractions, [0.2, 0.3, 0.5], reason: 'refus : rien ne change');
    t.weights = null;
    expect(t.fractions.every((f) => (f - 1 / 3).abs() < 1e-9), isTrue);
  });

  test('largeurs de colonnes inégales : le Word exporté les reprend', () async {
    final t = _table(2)..setWidthPercents([20, 30, 50]);
    final bytes = await DocxExporter().build(DocModel(blocks: [t]), const {});
    final xml = utf8.decode(ZipDecoder().decodeBytes(bytes).findFile('word/document.xml')!.content as List<int>);
    final widths = RegExp(r'<w:gridCol w:w="(\d+)"').allMatches(xml).map((m) => int.parse(m.group(1)!)).toList();
    expect(widths.length, 3);
    expect(widths[2] / widths[0], closeTo(2.5, 0.05));
  });

  test('fusion de cellules : modèle, sauvegarde et rangées suivantes', () {
    final t = _table(3);
    expect(t.mergeRight(0, 0), isTrue);
    expect(t.spanAt(0, 0), 2);
    expect(t.isCovered(0, 1), isTrue);
    expect(t.isCovered(0, 2), isFalse);
    expect(t.isCovered(1, 1), isFalse);
    expect(t.cells[0][0].map((r) => r.text).join(), 'L0 C0 L0 C1', reason: 'les textes sont réunis');
    expect(t.cells[0][1].map((r) => r.text).join(), '');
    expect(t.mergeRight(0, 0), isTrue, reason: 'on peut étendre à trois colonnes');
    expect(t.spanAt(0, 0), 3);
    expect(t.mergeRight(0, 0), isFalse, reason: 'plus de cellule à droite');
    final back = TableBlock.fromJson(t.toJson());
    expect(back.spanAt(0, 0), 3);
    expect(back.isCovered(0, 2), isTrue);
    t.addRow(0); // la fusion descend avec sa ligne
    expect(t.spanAt(1, 0), 3);
    expect(t.spanAt(0, 0), 1);
    expect(t.unmerge(1, 0), isTrue);
    expect(t.isCovered(1, 1), isFalse);
    t.mergeRight(2, 0);
    t.addColumn(1); // les fusions ne suivent pas les colonnes : elles sont retirées
    expect(t.spans, isEmpty);
  });

  test('fusion : la cellule fusionnée est plus large dans la mise en page', () {
    final t = _table(2)..mergeRight(0, 0);
    final layout = paginate(DocModel(blocks: [t]));
    final placed = layout.pages.first.whereType<PlacedTable>().first;
    final r0 = placed.cells.where((c) => c.row == 0).toList();
    final r1 = placed.cells.where((c) => c.row == 1).toList();
    expect(r0.length, 2, reason: 'une cellule fusionnée + une cellule seule');
    expect(r1.length, 3);
    expect(r0.first.rect.width, closeTo(r1[0].rect.width * 2, 0.01));
  });

  test('fusion : Word reçoit gridSpan sans cellule en trop, et le réimporte', () async {
    final t = _table(2)..mergeRight(0, 1);
    final bytes = await DocxExporter().build(DocModel(blocks: [t]), const {});
    final xml = utf8.decode(ZipDecoder().decodeBytes(bytes).findFile('word/document.xml')!.content as List<int>);
    expect(xml, contains('<w:gridSpan w:val="2"/>'));
    expect(RegExp('<w:tc>').allMatches(xml).length, 5, reason: '2 cellules en première rangée, 3 en seconde');
    final back = importDocx(bytes).model.blocks.whereType<TableBlock>().first;
    expect(back.colCount, 3);
    expect(back.spanAt(0, 1), 2);
  });
}
