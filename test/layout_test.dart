import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';

Paragraph para(String text, {ListKind list = ListKind.none}) =>
    Paragraph(runs: [TextRun(text, const CharStyle())], list: list);

Iterable<PlacedText> texts(LayoutResult r) =>
    r.pages.expand((p) => p).whereType<PlacedText>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('document vide : une page', () {
    final r = paginate(DocModel());
    expect(r.pageCount, 1);
  });

  test('un court paragraphe tient sur une page', () {
    final r = paginate(DocModel(blocks: [para('Bonjour')]));
    expect(r.pageCount, 1);
    expect(texts(r).single.text, 'Bonjour');
  });

  test('beaucoup de paragraphes : plusieurs pages, rien ne dépasse, rien ne se perd', () {
    final blocks = [for (var i = 0; i < 200; i++) para('Paragraphe numéro $i')];
    final doc = DocModel(blocks: blocks);
    final r = paginate(doc);
    expect(r.pageCount, greaterThan(1));
    final limit = doc.setup.pageHeight - doc.setup.marginBottom + 0.5;
    for (final page in r.pages) {
      for (final it in page) {
        expect(it.rect.bottom, lessThanOrEqualTo(limit));
        expect(it.rect.top, greaterThanOrEqualTo(doc.setup.marginTop - 0.01));
      }
    }
    for (var i = 0; i < blocks.length; i++) {
      final got = texts(r).where((t) => t.blockId == blocks[i].id).map((t) => t.text).join();
      expect(got, (blocks[i] as Paragraph).text);
    }
  });

  test('un long paragraphe est coupé entre les pages sans perdre de texte', () {
    final long = para(List.generate(900, (i) => 'mot$i').join(' '));
    final doc = DocModel(blocks: [para('Avant'), long, para('Après')]);
    final r = paginate(doc);
    expect(r.pageCount, greaterThan(1));
    final frags = texts(r).where((t) => t.blockId == long.id).toList();
    expect(frags.length, greaterThan(1));
    expect(frags.map((t) => t.text).join(), long.text);
    expect(frags.last.continues, isFalse);
    expect(frags.first.continues, isTrue);
  });

  test('saut de page : le contenu suivant commence sur une nouvelle page', () {
    final a = para('A');
    final b = para('B');
    final r = paginate(DocModel(blocks: [a, PageBreakBlock(), b]));
    expect(r.pageCount, 2);
    expect(r.pages[0].whereType<PlacedText>().single.text, 'A');
    expect(r.pages[1].whereType<PlacedText>().single.text, 'B');
  });

  test('listes numérotées et à puces', () {
    final r = paginate(DocModel(blocks: [
      para('un', list: ListKind.numbered),
      para('deux', list: ListKind.numbered),
      para('texte'),
      para('encore', list: ListKind.numbered),
      para('puce', list: ListKind.bullet),
    ]));
    final markers = texts(r).map((t) => t.marker).toList();
    expect(markers, ['1.', '2.', null, '1.', '•']);
  });

  test('tableau long : lignes réparties sur plusieurs pages, aucune coupée', () {
    final t = TableBlock.empty(120, 3);
    final doc = DocModel(blocks: [t]);
    final r = paginate(doc);
    expect(r.pageCount, greaterThan(1));
    final tables = r.pages.expand((p) => p).whereType<PlacedTable>().toList();
    expect(tables.fold<int>(0, (n, x) => n + x.cells.length), 120 * 3);
    final limit = doc.setup.pageHeight - doc.setup.marginBottom + 0.5;
    for (final tb in tables) {
      expect(tb.rect.bottom, lessThanOrEqualTo(limit));
    }
  });

  test('paysage : la largeur de contenu augmente', () {
    final portrait = DocModel(blocks: [para('x')]);
    final landscape = DocModel(setup: PageSetup(landscape: true), blocks: [para('x')]);
    expect(paginate(landscape).setup.contentWidth,
        greaterThan(paginate(portrait).setup.contentWidth));
  });

  test('retrait : le texte est décalé', () {
    final p = para('x')..indent = 36;
    final doc = DocModel(blocks: [p]);
    final it = texts(paginate(doc)).single;
    expect(it.rect.left, closeTo(doc.setup.marginLeft + 36, 0.01));
  });
}
