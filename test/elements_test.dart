import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/editor/doc_controller.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';

Paragraph para(String t) => Paragraph(runs: [TextRun(t, const CharStyle())]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('JSON : éléments, en-tête et pied de page survivent à un aller-retour', () {
    final doc = DocModel(
      elements: [
        DocElement(id: 'a', kind: ElementKind.image, assetId: 'img1', x: 10, y: 20, w: 100, h: 50, rotation: 15, opacity: 0.5, front: true, locked: true, scope: PageScope.custom, pages: [0, 2]),
        DocElement(id: 'b', kind: ElementKind.watermark, text: 'CONFIDENTIEL', fontSize: 80),
      ],
      header: HeaderConfig(enabled: true, company: 'ACME', template: 2, firstPageOnly: true),
      footer: FooterConfig(enabled: true, text: 'Page de pied', align: 2),
    );
    final back = DocModel.fromJsonString(doc.toJsonString());
    expect(back.elements.length, 2);
    final a = back.elements.first;
    expect([a.x, a.y, a.w, a.h, a.rotation, a.opacity], [10, 20, 100, 50, 15, 0.5]);
    expect(a.front && a.locked, isTrue);
    expect(a.scope, PageScope.custom);
    expect(a.pages, [0, 2]);
    expect(back.elements[1].text, 'CONFIDENTIEL');
    expect(back.header.company, 'ACME');
    expect(back.header.template, 2);
    expect(back.header.firstPageOnly, isTrue);
    expect(back.footer.align, 2);
  });

  test('ancien document sans éléments : s\'ouvre normalement', () {
    final back = DocModel.fromJsonString('{"v":1,"blocks":[]}');
    expect(back.elements, isEmpty);
    expect(back.header.enabled, isFalse);
  });

  test('portée des pages', () {
    final e = DocElement(id: 'a', kind: ElementKind.image, scope: PageScope.first);
    expect(e.appliesTo(0), isTrue);
    expect(e.appliesTo(1), isFalse);
    e.scope = PageScope.custom;
    e.pages = [1];
    expect(e.appliesTo(1), isTrue);
    expect(e.appliesTo(0), isFalse);
  });

  test('emplacements prédéfinis restent dans la page', () {
    final s = PageSetup();
    for (final slot in Slot.values) {
      final p = slotPosition(slot, s, 100, 60);
      expect(p.x, greaterThanOrEqualTo(0), reason: slot.name);
      expect(p.y, greaterThanOrEqualTo(0), reason: slot.name);
      expect(p.x + 100, lessThanOrEqualTo(s.pageWidth + 0.01), reason: slot.name);
      expect(p.y + 60, lessThanOrEqualTo(s.pageHeight + 0.01), reason: slot.name);
    }
    expect(slotPosition(Slot.topLeft, s, 100, 60).x, lessThan(slotPosition(Slot.topRight, s, 100, 60).x));
  });

  test('clic sur un élément tourné', () {
    final s = PageSetup();
    final e = DocElement(id: 'a', kind: ElementKind.image, x: 100, y: 100, w: 200, h: 20, rotation: 90);
    // centre (200,110) ; tourné de 90° : il devient vertical
    expect(e.hit(200, 110, s), isTrue);
    expect(e.hit(200, 190, s), isTrue);
    expect(e.hit(280, 110, s), isFalse);
  });

  test("l'en-tête pousse le texte vers le bas, uniquement où il s'affiche", () {
    final base = paginate(DocModel(blocks: [para('Bonjour')]));
    final y0 = base.pages.first.whereType<PlacedText>().first.rect.top;
    final doc = DocModel(
      blocks: [para('Bonjour')],
      header: HeaderConfig(enabled: true, company: 'ACME', address: '1 rue X', phone: '01', email: 'a@b.c', refs: 'SIRET 123', logoAssetId: 'l'),
    );
    final r = paginate(doc);
    final y1 = r.pages.first.whereType<PlacedText>().first.rect.top;
    expect(y1, greaterThan(y0));
    expect(y1, greaterThanOrEqualTo(doc.header.bottom - 0.01));
  });

  test('en-tête sur la première page seulement : les autres pages gardent la marge normale', () {
    final blocks = [for (var i = 0; i < 150; i++) para('Ligne $i')];
    final doc = DocModel(
        blocks: blocks, header: HeaderConfig(enabled: true, company: 'ACME', firstPageOnly: true, logoAssetId: 'l'));
    final r = paginate(doc);
    expect(r.pageCount, greaterThan(1));
    final first = r.pages[0].whereType<PlacedText>().first.rect.top;
    final second = r.pages[1].whereType<PlacedText>().first.rect.top;
    expect(first, greaterThan(second));
    expect(second, doc.setup.marginTop);
  });

  test('en-tête sur toutes les pages : texte sous l\'en-tête partout', () {
    final blocks = [for (var i = 0; i < 150; i++) para('Ligne $i')];
    final doc = DocModel(
        blocks: blocks, header: HeaderConfig(enabled: true, company: 'ACME', logoAssetId: 'l'));
    final r = paginate(doc);
    for (final p in r.pages) {
      expect(p.whereType<PlacedText>().first.rect.top, greaterThanOrEqualTo(doc.header.bottom - 0.01));
    }
  });

  test('pied de page : le texte ne descend pas dans sa zone', () {
    final blocks = [for (var i = 0; i < 150; i++) para('Ligne $i')];
    final doc = DocModel(blocks: blocks, footer: FooterConfig(enabled: true, text: 'Société ACME\nTél 01'));
    final r = paginate(doc);
    final limit = doc.setup.pageHeight - doc.footer.reserve + 0.5;
    for (final t in r.pages.expand((p) => p).whereType<PlacedText>()) {
      expect(t.rect.bottom, lessThanOrEqualTo(limit));
    }
  });

  test('DocController : ajout, déplacement, verrou, calques, duplication, suppression', () {
    var changes = 0;
    final c = DocController(DocModel(), onChanged: () => changes++);
    final img = c.addImage('x', 2.0, slot: Slot.topRight, width: 100);
    expect(img.h, 50);
    expect(c.selectedId, img.id);
    final x0 = img.x;
    c.moveElement(img.id, 10, 5);
    expect(img.x, x0 + 10);
    c.updateElement(img.id, (e) => e.locked = true);
    c.moveElement(img.id, 100, 100);
    expect(img.x, x0 + 10, reason: 'verrouillé : ne bouge pas');

    final bg = c.addBackground('bg');
    expect(c.model.elements.first.id, bg.id, reason: "l'arrière-plan va tout en bas");
    expect(bg.fullPage && bg.locked && !bg.front, isTrue);

    final wm = c.addWatermark('BROUILLON');
    expect(wm.kind, ElementKind.watermark);
    expect(wm.w, greaterThan(0));

    c.moveElementZ(wm.id, -1);
    expect(c.model.elements.map((e) => e.id).toList().indexOf(wm.id), 1);

    final dup = c.duplicateElement(img.id)!;
    expect(dup.locked, isFalse);
    expect(c.model.elements.length, 4);

    c.placeInSlot(dup.id, Slot.bottomLeft);
    expect(dup.x, kSlotMargin);

    c.removeElement(dup.id);
    expect(c.model.elements.length, 3);
    expect(changes, greaterThan(5));
    c.dispose();
  });

  test('redimensionner : garde les proportions', () {
    final c = DocController(DocModel());
    final img = c.addImage('x', 2.0, width: 100);
    c.resizeElementTo(img.id, 200);
    expect(img.w, 200);
    expect(img.h, 100);
    c.dispose();
  });

  test('base : bibliothèque d\'images et en-têtes enregistrés', () async {
    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final repo = AssetRepository(db.db);
    final a = await repo.add(kind: 'logo', name: 'Mon logo', bytes: Uint8List.fromList([1, 2, 3]), width: 40, height: 20);
    expect(a.aspect, 2);
    expect((await repo.list(kind: 'logo')).length, 1);
    expect(await repo.list(kind: 'image'), isEmpty);
    expect(await repo.loadBytes(a.id), [1, 2, 3]);
    await repo.setKind(a.id, 'image');
    expect((await repo.list(kind: 'image')).length, 1);
    await repo.rename(a.id, 'Autre');
    expect((await repo.get(a.id))!.name, 'Autre');
    await repo.saveHeaderPreset('Mon en-tête', '{"co":"X"}');
    expect((await repo.headerPresets()).single.name, 'Mon en-tête');
    await repo.delete(a.id);
    expect(await repo.list(), isEmpty);
    await db.close();
  });
}
