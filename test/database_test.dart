import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';
import 'package:studio_contrats/features/notes/notes_repository.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late DocumentRepository repo;

  setUp(() async {
    db = await AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = DocumentRepository(db.db);
  });

  tearDown(() => db.close());

  test('création et lecture d\'un document', () async {
    final d = await repo.create(title: 'Contrat de prêt', category: 'contrat');
    final got = await repo.get(d.id);
    expect(got, isNotNull);
    expect(got!.title, 'Contrat de prêt');
    expect(got.category, 'contrat');
    expect(got.favorite, isFalse);
  });

  test('titre vide devient « Sans titre »', () async {
    final d = await repo.create(title: '   ');
    expect(d.title, 'Sans titre');
  });

  test('recherche, catégories et tri par date', () async {
    await repo.create(title: 'Alpha', category: 'contrat');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.create(title: 'Beta', category: 'courrier');
    expect((await repo.list()).first.title, 'Beta');
    expect((await repo.list(query: 'alp')).map((d) => d.title), ['Alpha']);
    expect(
        (await repo.list(categories: ['courrier'])).map((d) => d.title), ['Beta']);
  });

  test('favoris, renommage et suppression', () async {
    final d = await repo.create(title: 'Doc');
    await repo.setFavorite(d.id, true);
    expect((await repo.list(favoritesOnly: true)).length, 1);
    await repo.rename(d.id, 'Nouveau nom');
    expect((await repo.get(d.id))!.title, 'Nouveau nom');
    await repo.delete(d.id);
    expect((await repo.get(d.id))!.inTrash, isTrue);
    await repo.purge(d.id);
    expect(await repo.get(d.id), isNull);
  });

  test('contenu : enregistrement, relecture et historique des versions', () async {
    final d = await repo.create(title: 'Contrat');
    expect(await repo.loadContent(d.id), '{}');
    await repo.saveContent(d.id, '{"v":1}');
    expect(await repo.loadContent(d.id), '{"v":1}');
    expect(await repo.versionCount(d.id), 0);
    await repo.saveContent(d.id, '{"v":2}', snapshot: true);
    expect(await repo.versionCount(d.id), 1);
    await repo.purge(d.id);
    expect(await repo.versionCount(d.id), 0);
  });

  test('paramètres : écriture puis relecture', () async {
    expect(await db.getSetting('theme'), isNull);
    await db.setSetting('theme', 'light');
    await db.setSetting('theme', 'dark');
    expect(await db.getSetting('theme'), 'dark');
  });

  test('statut, activité et statistiques', () async {
    final a = await repo.create(title: 'A');
    final b = await repo.create(title: 'B');
    await repo.setStatus(a.id, kStatusDone);
    await repo.setFavorite(b.id, true);
    final s = await repo.stats();
    expect(s.total, 2);
    expect(s.finalised, 1);
    expect(s.favorites, 1);
    expect(s.activityPerDay.length, 7);
    expect(s.activityPerDay.last, greaterThan(0));
    final act = await repo.recentActivity(limit: 20);
    expect(act.any((e) => e.kind == 'created'), isTrue);
    expect((await repo.get(a.id))!.isFinal, isTrue);
  });

  test('bloc-notes : créer, modifier, supprimer', () async {
    final notes = NotesRepository(db.db);
    final n = await notes.create();
    await notes.update(n.id, title: 'Idée', content: 'Texte');
    expect((await notes.get(n.id))!.displayTitle, 'Idée');
    expect((await notes.list()).length, 1);
    await notes.delete(n.id);
    expect(await notes.list(), isEmpty);
  });

  test('corbeille : mise à la corbeille, restauration, suppression définitive', () async {
    final a = await repo.create(title: 'A');
    final b = await repo.create(title: 'B');
    await repo.delete(a.id);
    expect((await repo.list()).map((d) => d.title), ['B']);
    final trash = await repo.list(trash: true);
    expect(trash.single.title, 'A');
    expect(trash.single.inTrash, isTrue);
    expect((await repo.stats()).total, 1, reason: 'la corbeille ne compte pas');
    expect(await repo.trashCount(), 1);
    await repo.restore(a.id);
    expect((await repo.list()).length, 2);
    await repo.delete(a.id);
    await repo.delete(b.id);
    expect(await repo.emptyTrash(), 2);
    expect(await repo.list(trash: true), isEmpty);
    expect(await repo.get(a.id), isNull);
  });

  test('brouillons : filtre par statut', () async {
    final a = await repo.create(title: 'A');
    await repo.create(title: 'B');
    await repo.setStatus(a.id, kStatusDone);
    expect((await repo.list(status: kStatusDraft)).map((d) => d.title), ['B']);
  });

  test('docs/base_de_donnees.sql correspond exactement à la base réelle', () async {
    final script = File('docs/base_de_donnees.sql').readAsStringSync();
    final ref = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
    for (final stmt in script.split(';')) {
      final s = stmt.split('\n').where((l) => !l.trimLeft().startsWith('--')).join('\n').trim();
      if (s.isNotEmpty) await ref.execute(s);
    }
    Future<Map<String, List<String>>> schema(Database d) async {
      final out = <String, List<String>>{};
      final tables = await d.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'");
      for (final r in tables) {
        final n = r['name'] as String;
        final cols = await d.rawQuery('PRAGMA table_info($n)');
        out[n] = [for (final c in cols) '${c['name']}:${c['type']}:${c['notnull']}:${c['pk']}']..sort();
      }
      return out;
    }

    final real = await schema(db.db);
    final doc = await schema(ref);
    await ref.close();
    expect(doc.keys.toSet(), real.keys.toSet());
    for (final k in real.keys) {
      expect(doc[k], real[k], reason: 'table $k');
    }
  });
}
