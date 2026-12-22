import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/find_replace.dart';
import 'package:studio_contrats/engine/model.dart';

DocModel _doc() {
  const bold = CharStyle(bold: true);
  const plain = CharStyle();
  final m = DocModel();
  m.blocks = [
    Paragraph(runs: const [TextRun('Le client ', plain), TextRun('Dupont', bold), TextRun(' signe. Client final.', plain)]),
    Paragraph(runs: const [TextRun('Aucun mot ici', plain)]),
  ];
  final t = TableBlock.empty(1, 2);
  t.cells[0][0] = const [TextRun('CLIENT A', plain)];
  t.cells[0][1] = const [TextRun('autre', plain)];
  m.blocks.add(t);
  return m;
}

void main() {
  test('compte les occurrences dans les paragraphes et les tableaux', () {
    final m = _doc();
    expect(countMatches(m, 'client'), 3);
    expect(countMatches(m, 'client', matchCase: true), 1);
    expect(countMatches(m, 'Client', matchCase: true), 1);
    expect(countMatches(m, ''), 0);
  });

  test('remplace tout en gardant le style', () {
    final m = _doc();
    final n = replaceMatches(m, 'Dupont', 'Martin');
    expect(n, 1);
    final p = m.blocks.first as Paragraph;
    expect(p.runs.firstWhere((r) => r.text == 'Martin').style.bold, isTrue);
    expect(p.runs.map((r) => r.text).join(), 'Le client Martin signe. Client final.');
  });

  test('remplacement à cheval sur deux styles', () {
    final m = _doc();
    final n = replaceMatches(m, 'client Dupont', 'partenaire');
    expect(n, 1);
    expect((m.blocks.first as Paragraph).runs.map((r) => r.text).join(), 'Le partenaire signe. Client final.');
  });

  test('un seul remplacement à la fois, dans l’ordre du document', () {
    final m = _doc();
    expect(replaceMatches(m, 'client', 'X', limit: 1), 1);
    expect((m.blocks.first as Paragraph).runs.map((r) => r.text).join(), 'Le X Dupont signe. Client final.');
    expect(countMatches(m, 'client'), 2);
    expect(replaceMatches(m, 'client', 'X'), 2);
    expect(countMatches(m, 'client'), 0);
    expect((m.blocks.last as TableBlock).cells[0][0].first.text, 'X A');
  });

  test('remplacement par du vide et mots', () {
    final m = _doc();
    replaceMatches(m, ' Dupont', '');
    expect((m.blocks.first as Paragraph).runs.map((r) => r.text).join(), 'Le client signe. Client final.');
    expect(wordCount(m), 11);
  });
}
