import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';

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
}
