import 'dart:typed_data';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/editor/doc_controller.dart';
import 'package:studio_contrats/engine/assistant.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';
import 'package:studio_contrats/features/templates/template_repository.dart';
import 'package:studio_contrats/features/templates/templates_page.dart';

Future<void> settle(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('Catalogue : identifiants uniques, catégories valides, chaque catégorie remplie', () {
    final ids = kTemplates.map((t) => t.id).toSet();
    expect(ids.length, kTemplates.length);
    expect(kTemplates.length, greaterThanOrEqualTo(50));
    for (final t in kTemplates) {
      expect(kTemplateCategories.containsKey(t.category), isTrue, reason: t.id);
      expect(t.title.trim(), isNotEmpty);
      expect(t.description.trim(), isNotEmpty);
    }
    for (final c in kTemplateCategories.keys) {
      expect(kTemplates.where((t) => t.category == c), isNotEmpty, reason: c);
    }
    for (final t in kTemplates) {
      for (final c in t.clauses) {
        expect(kClauses.containsKey(c), isTrue, reason: '${t.id}: clause $c inconnue');
      }
    }
  });

  test('Chaque modèle se construit, se pagine et survit à l’enregistrement', () {
    for (final t in kTemplates) {
      final m = buildTemplate(t, now: DateTime(2026, 12, 9));
      expect(m.blocks, isNotEmpty, reason: t.id);
      for (final b in m.blocks) {
        if (b is Paragraph) expect(b.text.contains('\n'), isFalse, reason: '${t.id} : saut de ligne dans un paragraphe');
      }
      expect(m.fields['date'], '09/12/2026');
      final back = DocModel.fromJsonString(m.toJsonString());
      expect(back.blocks.length, m.blocks.length, reason: t.id);
      expect(back.fields['date'], '09/12/2026');
      expect(paginate(back).pageCount, greaterThanOrEqualTo(1), reason: t.id);
      if (t.kind == TemplateKind.contract) {
        expect(m.plainText, contains('ARTICLE 1'));
        expect(m.plainText, contains('Fait à'));
        expect(m.fieldKeys, containsAll(['partie_1', 'partie_2', 'date', 'lieu']));
        expect(paginate(m).pageCount, greaterThanOrEqualTo(1));
      }
    }
  });

  test('Champs : remplacés dans l’aperçu, visibles tant qu’ils sont vides, modèle d’origine intact', () {
    final m = buildTemplate(templateById('pret-particuliers')!, now: DateTime(2026, 12, 9));
    expect(m.fieldKeys, contains('montant'));
    m.fields['montant'] = '500 000 FCFA';
    m.fields['partie_1'] = 'Marlène A.';
    final r = m.resolved();
    expect(r.plainText, contains('500 000 FCFA'));
    final parties = r.blocks.whereType<TableBlock>().first;
    expect(parties.cells[1][0].first.text, 'Marlène A.');
    expect(parties.cells[1][1].first.text, '{{partie_2}}'); // non renseigné : reste visible
    expect(m.plainText, contains('{{montant}}')); // le texte du document n'est pas modifié
    expect(DocModel.fieldKey('  Nom du Client '), 'nom_du_client');
    expect(m.substitute('{{ Montant }}'), '500 000 FCFA');
    // l'aperçu paginé utilise bien les valeurs
    expect(paginate(m).pageCount, greaterThanOrEqualTo(1));
    // les valeurs survivent à l'enregistrement
    expect(DocModel.fromJsonString(m.toJsonString()).fields['montant'], '500 000 FCFA');
  });

  test('Assistant : détecte, ne modifie rien seul, corrige à la demande', () {
    final m = DocModel(blocks: [
      Paragraph(runs: [const TextRun('contrat de prestation  entre les parties! Voir {{partie_1}} et {{partie_2}}', CharStyle())]),
      Paragraph(),
      Paragraph(),
      Paragraph(),
      Paragraph(runs: [const TextRun('Article 1 – Objet', CharStyle())]),
    ]);
    final before = m.toJsonString();
    final s = analyze(m);
    expect(m.toJsonString(), before, reason: 'analyser ne modifie jamais le document');
    final ids = s.map((e) => e.id).toList();
    expect(ids, contains('fields'));
    expect(ids.any((i) => i.startsWith('dbl-')), isTrue);
    expect(ids.any((i) => i.startsWith('cap-')), isTrue);
    expect(ids.any((i) => i.startsWith('pun-')), isTrue);
    expect(ids, contains('empty'));
    expect(ids, contains('closing'));
    for (final e in s.where((e) => e.fix != null)) {
      e.fix!(m);
    }
    final p = m.blocks.first as Paragraph;
    expect(p.text.startsWith('Contrat'), isTrue);
    expect(p.text.contains('  '), isFalse);
    expect(p.text, contains('parties !'));
    expect(m.plainText, contains('Fait à {{lieu}}, le {{date}}.'));
    final emptyCount = m.blocks.whereType<Paragraph>().where((x) => x.text.trim().isEmpty).length;
    expect(emptyCount, lessThanOrEqualTo(1));
    // après correction, ces suggestions disparaissent
    final again = analyze(m).map((e) => e.id).toList();
    expect(again.any((i) => i.startsWith('dbl-') || i.startsWith('cap-') || i == 'empty' || i == 'closing'), isFalse);
  });

  test('Assistant : un modèle complet ne déclenche que les champs à renseigner', () {
    final m = buildTemplate(templateById('prestation')!);
    final ids = analyze(m).map((e) => e.id).toList();
    expect(ids, contains('fields'));
    expect(ids.any((i) => i.startsWith('dbl-') || i.startsWith('cap-') || i.startsWith('end-')), isFalse);
    expect(ids.contains('closing'), isFalse);
  });

  testWidgets('DocController : insertion d’un champ à la position du curseur', (tester) async {
    final doc = DocController(DocModel(blocks: [
      Paragraph(runs: [const TextRun('Bonjour , bienvenue', CharStyle())])
    ]));
    final p = doc.model.blocks.first as Paragraph;
    final ctl = doc.controllerFor(p.id, p.runs);
    expect(doc.insertAtCursor('x'), isFalse, reason: 'aucun paragraphe actif');
    doc.activeKey = p.id;
    ctl.selection = const TextSelection.collapsed(offset: 8);
    expect(doc.insertAtCursor('{{nom_client}}'), isTrue);
    expect(ctl.text, 'Bonjour {{nom_client}}, bienvenue');
    expect((doc.snapshot().blocks.first as Paragraph).text, 'Bonjour {{nom_client}}, bienvenue');
    doc.dispose();
  });

  test('Migration v5 → v6 réelle : modèles personnels créés sans perte', () async {
    final dir = await Directory.systemTemp.createTemp('mig6');
    final path = '${dir.path}/old.db';
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(version: 5, onCreate: (d, v) async {
      await d.execute('CREATE TABLE marker (x INTEGER)');
      await d.insert('marker', {'x': 7});
      // base v5 réaliste : la table des images existe déjà
      await d.execute(
          'CREATE TABLE assets (id TEXT PRIMARY KEY, kind TEXT NOT NULL, name TEXT NOT NULL, mime TEXT NOT NULL DEFAULT \'\', bytes BLOB NOT NULL, width INTEGER NOT NULL DEFAULT 0, height INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, spec TEXT)');
      await d.insert('assets',
          {'id': 'a1', 'kind': 'image', 'name': 'x', 'bytes': Uint8List.fromList([1]), 'created_at': 4242});
    }));
    await old.close();
    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    final repo = TemplateRepository(db.db);
    final t = await repo.add(name: 'Mon contrat', category: 'contrat', content: '{"v":2}');
    expect((await repo.list()).single.name, 'Mon contrat');
    await repo.rename(t.id, 'Renommé');
    expect((await repo.list()).single.name, 'Renommé');
    await repo.delete(t.id);
    expect(await repo.list(), isEmpty);
    expect((await db.db.query('marker')).single['x'], 7);
    // migration v7 : date de modification des images reprise de la création + table des suppressions
    expect((await db.db.query('assets')).single['updated_at'], 4242);
    // la suppression du modèle a bien laissé une trace à propager aux autres appareils
    expect((await db.db.query('tombstones')).single['kind'], 'template');
    await db.db.close();
    await dir.delete(recursive: true);
  });

  testWidgets('Page Modèles : recherche, utilisation d’un modèle, enregistrement comme modèle', (tester) async {
    tester.view.physicalSize = const Size(1300, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = (await tester.runAsync(() => AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: Scaffold(body: TemplatesPage())),
    ));
    await settle(tester, 2);

    expect(find.text('Mes modèles'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'véhicule');
    await tester.pump();
    expect(find.text('Contrat de vente de véhicule'), findsOneWidget);
    expect(find.text('Lettre de démission'), findsNothing);

    await tester.tap(find.text('Contrat de vente de véhicule'));
    await tester.pumpAndSettle();
    expect(find.text('2. Design de la page'), findsOneWidget);
    expect(find.text('Prestige'), findsWidgets);
    await tester.tap(find.text('Créer le document'));
    await settle(tester);

    final repo = DocumentRepository(db.db);
    final docs = (await tester.runAsync(() => repo.list()))!;
    expect(docs.length, 1);
    expect(docs.single.title, 'Contrat de vente de véhicule');
    expect(docs.single.category, 'contrat');
    final content = (await tester.runAsync(() => repo.loadContent(docs.single.id)))!;
    final model = DocModel.fromJsonString(content);
    expect(model.plainText, contains('ARTICLE 1'));
    expect(model.fields['date'], isNotEmpty);
    expect(model.designId, isNot('aucun'));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });
}
