import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/model.dart';

void main() {
  test('aller-retour JSON : paragraphes, styles, tableau, saut de page, mise en page', () {
    final doc = DocModel(
      setup: PageSetup(landscape: true, marginLeft: 50, showPageNumbers: false),
      blocks: [
        Paragraph(
          runs: [
            const TextRun('Titre ', CharStyle(bold: true, size: 20, color: 0xFFC0392B)),
            const TextRun('suite', CharStyle(italic: true, underline: true, font: 'Caladea')),
          ],
          align: ParaAlign.justify,
          list: ListKind.numbered,
          preset: ParaPreset.heading1,
          lineHeight: 1.5,
          indent: 18,
        ),
        PageBreakBlock(),
        TableBlock.empty(2, 3)..cells[1][2] = [const TextRun('Total', CharStyle(bold: true))],
      ],
    );
    final copy = DocModel.fromJsonString(doc.toJsonString());
    expect(copy.setup.landscape, isTrue);
    expect(copy.setup.marginLeft, 50);
    expect(copy.setup.showPageNumbers, isFalse);
    expect(copy.blocks.length, 3);
    final p = copy.blocks[0] as Paragraph;
    expect(p.text, 'Titre suite');
    expect(p.runs[0].style.bold, isTrue);
    expect(p.runs[0].style.color, 0xFFC0392B);
    expect(p.runs[1].style.font, 'Caladea');
    expect(p.align, ParaAlign.justify);
    expect(p.list, ListKind.numbered);
    expect(p.preset, ParaPreset.heading1);
    expect(p.lineHeight, 1.5);
    expect(p.indent, 18);
    expect(copy.blocks[1], isA<PageBreakBlock>());
    final t = copy.blocks[2] as TableBlock;
    expect(t.rowCount, 2);
    expect(t.colCount, 3);
    expect(t.cells[1][2].first.text, 'Total');
  });

  test('contenu vide ou invalide : document vierge', () {
    for (final s in [null, '', '   ', '{pas du json', '[]', '{"blocks": 5}']) {
      final d = DocModel.fromJsonString(s);
      expect(d.blocks.length, 1);
      expect(d.blocks.first, isA<Paragraph>());
    }
  });

  test('styles prédéfinis : taille, gras, espacements', () {
    final p = Paragraph(runs: [const TextRun('Bonjour', CharStyle())]);
    p.applyPreset(ParaPreset.heading1);
    expect(p.runs.first.style.size, 18);
    expect(p.runs.first.style.bold, isTrue);
    expect(p.spaceBefore, 12);
    p.applyPreset(ParaPreset.normal);
    expect(p.runs.first.style.size, 11);
    expect(p.runs.first.style.bold, isFalse);
  });

  test('tableau : ajout et suppression de lignes et colonnes', () {
    final t = TableBlock.empty(2, 2);
    t.addRow();
    t.addColumn(1);
    expect(t.rowCount, 3);
    expect(t.colCount, 3);
    t.removeRow(0);
    t.removeColumn(0);
    expect(t.rowCount, 2);
    expect(t.colCount, 2);
    // Impossible de supprimer la dernière ligne / colonne.
    final one = TableBlock.empty(1, 1);
    one.removeRow(0);
    one.removeColumn(0);
    expect(one.rowCount, 1);
    expect(one.colCount, 1);
  });

  test('format A4 : portrait et paysage', () {
    final s = PageSetup();
    expect(s.pageWidth, closeTo(595.28, 0.01));
    expect(s.pageHeight, closeTo(841.89, 0.01));
    s.landscape = true;
    expect(s.pageWidth, closeTo(841.89, 0.01));
  });
}
