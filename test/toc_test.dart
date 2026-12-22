import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/toc.dart';

Paragraph _h(String t, ParaPreset p) => Paragraph(runs: [TextRun(t, const CharStyle(bold: true))], preset: p);
Paragraph _t(String t) => Paragraph(runs: [TextRun(t, const CharStyle())]);

DocModel _doc() {
  final m = DocModel();
  m.blocks = [
    _h('ARTICLE 1 — OBJET', ParaPreset.heading2),
    _t('Texte'),
    PageBreakBlock(),
    _h('ARTICLE 2 — PRIX', ParaPreset.heading2),
    _t('Texte'),
  ];
  return m;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('page de garde : titre en majuscules puis saut de page', () {
    final b = buildCoverPage(title: 'Contrat de prêt', subtitle: 'Entre A et B', organisation: 'Ma Société', date: '01/02/2027');
    expect(b.whereType<Paragraph>().any((p) => p.text == 'CONTRAT DE PRÊT'), isTrue);
    expect(b.last, isA<PageBreakBlock>());
    final m = _doc();
    m.blocks.insertAll(0, b);
    expect(paginate(m).pageCount, greaterThanOrEqualTo(3));
  });

  test('table des matières : titres et bons numéros de page, mise à jour', () {
    final m = _doc();
    final i = insertOrUpdateToc(m, at: 0);
    expect(i, 0);
    final t = m.blocks[1] as TableBlock;
    expect(t.rowCount, 2);
    expect(t.cells[0][0].first.text.trim(), 'ARTICLE 1 — OBJET');
    expect(t.cells[1][0].first.text.trim(), 'ARTICLE 2 — PRIX');
    // la table tient sur la page 1, l'article 2 est après le saut de page
    expect(t.cells[0][1].first.text, '1');
    expect(t.cells[1][1].first.text, '2');
    // ajout d'une page de garde : tout est décalé après mise à jour
    m.blocks.insertAll(0, buildCoverPage(title: 'X'));
    insertOrUpdateToc(m);
    final t2 = m.blocks[tocIndex(m) + 1] as TableBlock;
    expect(t2.cells[0][1].first.text, '2');
    expect(t2.cells[1][1].first.text, '3');
    expect(m.blocks.whereType<TableBlock>().length, 1, reason: 'une seule table des matières');
  });

  test('sans titre : message explicatif', () {
    final m = DocModel(blocks: [_t('Rien')]);
    insertOrUpdateToc(m, at: 0);
    final t = m.blocks[1] as TableBlock;
    expect(t.cells[0][0].first.text, contains('Titre'));
  });
}
