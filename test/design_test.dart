import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/engine/signature_presets.dart';
import 'package:studio_contrats/engine/stamp.dart';
import 'package:studio_contrats/engine/stamp_presets.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';
import 'package:studio_contrats/editor/decor.dart';
import 'package:studio_contrats/engine/design.dart';
import 'package:studio_contrats/engine/field_info.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/templates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Chaque design se dessine et laisse le texte lisible dans les marges', () {
    for (final d in kDesigns) {
      final m = buildTemplate(templateById('prestation')!, designId: d.id, paletteId: 'bordeaux');
      expect(m.designId, d.id);
      expect(designOps(m.setup, d.id, 'bordeaux'), isNotEmpty, reason: d.id);
      expect(m.setup.contentWidth, greaterThan(300), reason: d.id);
      expect(paginate(m).pageCount, greaterThanOrEqualTo(1));
    }
    expect(designOps(PageSetup(), 'aucun', 'marine'), isEmpty);
  });

  test('Le titre prend la couleur et la police du design ; changer de palette recolore', () {
    final m = buildTemplate(templateById('pret-particuliers')!, designId: 'prestige', paletteId: 'marine');
    final title = m.blocks.first as Paragraph;
    expect(title.runs.first.style.color, paletteById('marine').primary);
    expect(title.runs.first.style.font, 'Caladea');
    applyDesign(m, 'moderne', 'emeraude');
    final t2 = m.blocks.first as Paragraph;
    expect(t2.runs.first.style.color, paletteById('emeraude').primary);
    expect(t2.runs.first.style.font, 'Carlito');
    expect(m.setup.marginLeft, designById('moderne')!.marginLeft);
    // le texte n'a pas changé
    expect(t2.text, title.text);
    // la couleur d'accent des libellés suit aussi
    final table = m.blocks.whereType<TableBlock>().first;
    expect(table.cells.first.first.first.style.color, paletteById('emeraude').accent);
  });

  test('Design, palette et décalage d’en-tête survivent à l’enregistrement', () {
    final m = buildTemplate(templateById('prestation')!, designId: 'notarial', paletteId: 'violet');
    final back = DocModel.fromJsonString(m.toJsonString());
    expect(back.designId, 'notarial');
    expect(back.designPalette, 'violet');
    expect(back.header.topOffset, designById('notarial')!.headerTop);
    expect(DocModel.fromJsonString(DocModel().toJsonString()).designId, 'aucun');
  });

  test('Le contrat contient parties, préambule, articles, zone de cachet et signatures', () {
    final m = buildTemplate(templateById('pret-interets')!);
    final text = m.plainText;
    expect(text, contains('ENTRE LES SOUSSIGNÉS'));
    expect(text, contains('PRÉAMBULE'));
    expect(text, contains('ARTICLE 1 — OBJET'));
    final tables = m.blocks.whereType<TableBlock>().toList();
    expect(tables.length, 2);
    expect(tables.first.colCount, 2); // deux parties côte à côte
    expect(tables.last.colCount, 3); // signature, cachet, signature
    expect(tables.last.cells.first[1].first.text, 'CACHET');
    expect(m.fieldKeys, containsAll(['id_partie_1', 'contact_partie_2']));
  });

  test('Formulaire guidé : libellés lisibles et regroupement', () {
    final t = templateById('pret-interets')!;
    final g = groupFields(buildTemplate(t).fieldKeys, t.roles);
    expect(g.keys, contains('Les parties'));
    final labels = g['Les parties']!.map((f) => f.label).toList();
    expect(labels, contains('Prêteur — nom complet ou raison sociale'));
    expect(labels, contains('Emprunteur — adresse'));
    expect(g['Montants']!.map((f) => f.key), contains('montant'));
    // aucune clef brute affichée à l'utilisateur
    for (final list in g.values) {
      for (final f in list) {
        expect(f.label.contains('_'), isFalse, reason: f.key);
      }
    }
  });

  test('Modèles de cachets : tous se dessinent, s’enregistrent et se rouvrent', () async {
    expect(kStampPresets.length, greaterThanOrEqualTo(15));
    expect(kStampPresets.map((p) => p.id).toSet().length, kStampPresets.length);
    for (final p in kStampPresets) {
      final s = p.build();
      expect(s.texts, isNotEmpty, reason: p.id);
      final back = StampSpec.decode(s.encode());
      expect(back.shape, s.shape, reason: p.id);
      expect(back.texts.length, s.texts.length);
      final r = await renderStampPng(s, pixelWidth: 200);
      expect(r.bytes.length, greaterThan(100), reason: p.id);
      expect(r.bytes.sublist(1, 4), [0x50, 0x4E, 0x47], reason: p.id);
    }
    expect(kStampPresets.any((p) => p.build().shape == StampShape.circle), isTrue);
    expect(kStampPresets.any((p) => p.build().texts.any((t) => t.mode == TextMode.arcTop)), isTrue);
  });

  test('Modèles de signatures : appliqués sans perdre le tracé ni le nom', () async {
    expect(kSignaturePresets.length, greaterThanOrEqualTo(8));
    for (final p in kSignaturePresets) {
      final s = SignatureSpec(name: 'A B', role: 'Directrice', strokes: [
        [const Offset(0, 0), const Offset(50, 40), const Offset(100, 10)]
      ]);
      final h0 = s.totalHeight;
      p.applyTo(s);
      expect(s.name, 'A B');
      expect(s.strokes.length, 1);
      expect(s.totalHeight, p.header.isEmpty ? h0 : greaterThan(h0), reason: p.id);
      final back = SignatureSpec.decode(s.encode());
      expect(back.header, p.header);
      expect(back.frame, p.frame);
      expect(back.dotted, p.dotted);
      expect(back.showLine, p.showLine);
      final r = await renderSignaturePng(s, pixelWidth: 200);
      expect(r.bytes.length, greaterThan(100), reason: p.id);
    }
  });

  test('Un titre n’est jamais seul en bas de page', () {
    final m = buildTemplate(templateById('pret-interets')!, designId: 'prestige');
    final layout = paginate(m);
    for (final page in layout.pages) {
      if (page.isEmpty) continue;
      final last = page.last;
      if (last is PlacedText) {
        final b = m.blocks.whereType<Paragraph>().firstWhere((p) => p.id == last.blockId);
        expect(b.preset == ParaPreset.normal || last.continues, isTrue, reason: 'titre orphelin : ${b.text}');
      }
    }
  });
}
