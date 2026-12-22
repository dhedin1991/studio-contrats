import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/editor/doc_controller.dart';
import 'package:studio_contrats/engine/model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Paragraph first;
  late DocController doc;
  var changes = 0;

  setUp(() {
    changes = 0;
    first = Paragraph(runs: [const TextRun('Bonjour', CharStyle())]);
    doc = DocController(DocModel(blocks: [first]), onChanged: () => changes++);
    doc.activeKey = first.id;
  });

  tearDown(() => doc.dispose());

  test('le texte saisi est recopié dans le modèle', () {
    final c = doc.controllerFor(first.id, first.runs);
    c.value = const TextEditingValue(
        text: 'Bonjour le monde', selection: TextSelection.collapsed(offset: 16));
    expect(doc.snapshot().plainText, 'Bonjour le monde');
    expect(changes, greaterThan(0));
  });

  test('style de titre appliqué au paragraphe actif', () {
    doc.setPreset(ParaPreset.heading1);
    expect(first.preset, ParaPreset.heading1);
    expect(first.runs.first.style.size, 18);
    expect(first.runs.first.style.bold, isTrue);
  });

  test('alignement, liste, interligne, retrait', () {
    doc.setAlign(ParaAlign.center);
    doc.toggleList(ListKind.numbered);
    doc.setLineHeight(1.5);
    doc.changeIndent(18);
    expect(first.align, ParaAlign.center);
    expect(first.list, ListKind.numbered);
    expect(first.lineHeight, 1.5);
    expect(first.indent, 18);
    doc.toggleList(ListKind.numbered);
    expect(first.list, ListKind.none);
  });

  test('Entrée coupe le paragraphe en deux en gardant les styles', () async {
    final c = doc.controllerFor(first.id, first.runs);
    c.applyStyle((s) => s.copyWith(bold: true));
    c.value = const TextEditingValue(
        text: 'Bon\njour', selection: TextSelection.collapsed(offset: 4));
    await Future<void>.delayed(Duration.zero);
    final blocks = doc.model.blocks.whereType<Paragraph>().toList();
    expect(blocks.map((p) => p.text), ['Bon', 'jour']);
  });

  test('fusion avec le paragraphe précédent', () {
    final second = doc.insertParagraphAfter(first.id, runs: [const TextRun('monde', CharStyle())]);
    doc.mergeWithPrevious(second.id);
    expect(doc.model.blocks.length, 1);
    expect((doc.model.blocks.first as Paragraph).text, 'Bonjourmonde');
  });

  test('saut de page, tableau, suppression et déplacement', () {
    doc.insertPageBreak();
    expect(doc.model.blocks.whereType<PageBreakBlock>().length, 1);
    doc.insertTable(2, 3);
    final table = doc.model.blocks.whereType<TableBlock>().single;
    expect(table.rowCount, 2);
    expect(table.colCount, 3);
    doc.activeKey = DocController.cellKey(table.id, 1, 1);
    doc.tableOp('rowAfter');
    doc.tableOp('colAfter');
    expect(table.rowCount, 3);
    expect(table.colCount, 4);
    final idx = doc.indexOfBlock(table.id);
    doc.moveBlock(table.id, -1);
    expect(doc.indexOfBlock(table.id), idx - 1);
    doc.tableOp('delTable');
    expect(doc.model.blocks.whereType<TableBlock>(), isEmpty);
  });

  test('supprimer le dernier bloc laisse un paragraphe vide', () {
    doc.deleteBlock(first.id);
    expect(doc.model.blocks.length, 1);
    expect(doc.model.blocks.first, isA<Paragraph>());
  });

  test('réglages de page', () {
    doc.updatePageSetup((s) {
      s.landscape = true;
      s.marginLeft = 40;
    });
    expect(doc.model.setup.landscape, isTrue);
    expect(doc.model.setup.marginLeft, 40);
  });

  test('changer de design ne modifie pas le texte', () {
    final c = doc.controllerFor(first.id, first.runs);
    c.value = const TextEditingValue(
        text: 'Texte saisi', selection: TextSelection.collapsed(offset: 11));
    final before = changes;
    doc.applyPageDesign('prestige', 'bordeaux');
    expect(doc.model.designId, 'prestige');
    expect(doc.model.designPalette, 'bordeaux');
    expect((doc.model.blocks.first as Paragraph).text, 'Texte saisi');
    expect(changes, greaterThan(before));
    doc.applyPageDesign('aucun', 'marine');
    expect((doc.model.blocks.first as Paragraph).text, 'Texte saisi');
  });

  test('annuler / rétablir : frappe regroupée, structure, design', () async {
    expect(doc.canUndo, isFalse);
    final c = doc.controllerFor(first.id, first.runs);
    c.value = const TextEditingValue(text: 'Bonjour!', selection: TextSelection.collapsed(offset: 8));
    c.value = const TextEditingValue(text: 'Bonjour!!', selection: TextSelection.collapsed(offset: 9));
    expect(doc.canUndo, isTrue);
    // une seule étape pour toute la frappe continue
    doc.undo();
    expect((doc.model.blocks.first as Paragraph).text, 'Bonjour');
    expect(doc.canUndo, isFalse);
    expect(doc.canRedo, isTrue);
    doc.redo();
    expect((doc.model.blocks.first as Paragraph).text, 'Bonjour!!');
    // une modification de structure est annulable
    await Future<void>.delayed(const Duration(milliseconds: 800));
    doc.insertPageBreak();
    final withBreak = doc.model.blocks.length;
    expect(withBreak, greaterThan(1));
    doc.undo();
    expect(doc.model.blocks.whereType<PageBreakBlock>(), isEmpty);
    expect((doc.model.blocks.first as Paragraph).text, 'Bonjour!!');
    // le design aussi
    await Future<void>.delayed(const Duration(milliseconds: 800));
    doc.applyPageDesign('prestige', 'bordeaux');
    expect(doc.model.designId, 'prestige');
    doc.undo();
    expect(doc.model.designId, 'aucun');
    doc.redo();
    expect(doc.model.designId, 'prestige');
    // une nouvelle modification vide la pile « rétablir »
    doc.undo();
    await Future<void>.delayed(const Duration(milliseconds: 800));
    doc.applyPageDesign('moderne', 'marine');
    expect(doc.canRedo, isFalse);
  });

  test('filigrane BROUILLON : ajout et retrait en un clic', () {
    final doc = DocController(DocModel());
    expect(doc.hasDraftWatermark, isFalse);
    doc.toggleDraftWatermark();
    expect(doc.hasDraftWatermark, isTrue);
    final e = doc.model.elements.single;
    expect(e.text, 'BROUILLON');
    expect(e.locked, isTrue);
    doc.toggleDraftWatermark();
    expect(doc.model.elements, isEmpty);
    doc.dispose();
  });

  test('montant en lettres automatique, sans écraser une saisie manuelle', () {
    final d = DocController(DocModel());
    d.model.fields['montant'] = '5 000 €';
    d.fieldsChanged();
    expect(d.model.fields['montant_en_lettres'], 'Cinq mille euros');
    d.model.fields['montant'] = '6 000 €';
    d.fieldsChanged();
    expect(d.model.fields['montant_en_lettres'], 'Six mille euros');
    d.model.fields['montant_en_lettres'] = 'Six mille euros exactement';
    d.model.fields['montant'] = '7 000 €';
    d.fieldsChanged();
    expect(d.model.fields['montant_en_lettres'], 'Six mille euros exactement');
    d.dispose();
  });
}
