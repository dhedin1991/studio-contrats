import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';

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
    await repo.delete(d.id);
    expect(await repo.versionCount(d.id), 0);
  });

  test('paramètres : écriture puis relecture', () async {
    expect(await db.getSetting('theme'), isNull);
    await db.setSetting('theme', 'light');
    await db.setSetting('theme', 'dark');
    expect(await db.getSetting('theme'), 'dark');
  });
}
