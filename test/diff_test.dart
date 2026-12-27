import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/diff.dart';
import 'package:studio_contrats/engine/model.dart';

DocModel _doc(List<String> lines) => DocModel(blocks: [for (final l in lines) Paragraph(runs: [TextRun(l, const CharStyle())])]);

void main() {
  test('comparaison : lignes ajoutées, supprimées et identiques', () {
    final a = _doc(['Article 1', 'Montant : 1000 €', 'Article 3']).toJsonString();
    final b = _doc(['Article 1', 'Montant : 1500 €', 'Article 3', 'Article 4']).toJsonString();
    final d = compareDocuments(a, b);
    expect(d.where((l) => l.kind == DiffKind.same).map((l) => l.text), ['Article 1', 'Article 3']);
    expect(d.where((l) => l.kind == DiffKind.removed).map((l) => l.text), ['Montant : 1000 €']);
    expect(d.where((l) => l.kind == DiffKind.added).map((l) => l.text), ['Montant : 1500 €', 'Article 4']);
  });

  test('deux documents identiques : aucune différence', () {
    final a = _doc(['Un', 'Deux']).toJsonString();
    expect(compareDocuments(a, a).every((l) => l.kind == DiffKind.same), isTrue);
  });

  test('les tableaux sont comparés rangée par rangée', () {
    final t1 = DocModel(blocks: [TableBlock.empty(2, 2)]);
    final t2 = DocModel(blocks: [TableBlock.empty(2, 2)]);
    ((t2.blocks.first as TableBlock).cells[1][0] = [const TextRun('Total', CharStyle())]);
    final d = compareDocuments(t1.toJsonString(), t2.toJsonString());
    expect(d.any((l) => l.kind == DiffKind.added && l.text.contains('Total')), isTrue);
  });
}
