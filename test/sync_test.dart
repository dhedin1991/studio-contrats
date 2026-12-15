import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/editor/history_dialog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';
import 'package:studio_contrats/features/notes/notes_repository.dart';
import 'package:studio_contrats/sync/backup_service.dart';
import 'package:studio_contrats/sync/snapshot.dart';

void main() {
  sqfliteFfiInit();

  late Directory tmp;
  late AppDatabase a;
  late AppDatabase b;
  late DocumentRepository ra;
  late DocumentRepository rb;

  Future<AppDatabase> open(String name) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: '${tmp.path}/$name.db');

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sync_test');
    a = await open('a');
    b = await open('b');
    ra = DocumentRepository(a.db);
    rb = DocumentRepository(b.db);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    tmp.deleteSync(recursive: true);
  });

  Future<void> setDoc(AppDatabase d, String id, {String? content, String? title, required int at}) =>
      d.db.update(
          'documents',
          {if (content != null) 'content': content, if (title != null) 'title': title, 'updated_at': at},
          where: 'id = ?',
          whereArgs: [id]);

  Future<Map<String, Object?>> docRow(AppDatabase d, String id) async =>
      (await d.db.query('documents', where: 'id = ?', whereArgs: [id])).first;

  Future<Snapshot> snap(AppDatabase d, [String dev = 'x']) => exportSnapshot(d.db, deviceId: dev);

  test('fichier de sauvegarde : aller-retour avec images, sans réglages de sécurité', () async {
    final doc = await ra.create(title: 'Contrat', category: 'contrat');
    await ra.saveContent(doc.id, '{"x":1}', snapshot: true);
    await AssetRepository(a.db)
        .add(kind: 'image', name: 'Logo', bytes: Uint8List.fromList([1, 2, 3, 250]), width: 2, height: 2, spec: '{"s":1}');
    await a.setSetting('sec_hash', 'SECRET');
    final bytes = encodeSnapshot(await snap(a, 'devA'));
    expect(String.fromCharCodes(bytes).contains('SECRET'), isFalse);
    final s = decodeSnapshot(bytes);
    expect(s.deviceId, 'devA');
    expect(s.documentCount, 1);
    expect(s.assetCount, 1);
    expect(s.assetBytes.values.single, [1, 2, 3, 250]);
    expect(s.tables['document_versions']!.length, 1);
  });

  test('fichier invalide : message clair', () {
    expect(() => decodeSnapshot(Uint8List.fromList([1, 2, 3])), throwsA(isA<BackupFormatException>()));
  });

  test('fusion : ajoute ce qui manque, ne touche pas le reste', () async {
    final d1 = await ra.create(title: 'Un');
    final d2 = await rb.create(title: 'Deux');
    final r = await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect(r.added, 1);
    expect((await rb.list()).map((e) => e.title).toSet(), {'Un', 'Deux'});
    expect(await rb.get(d1.id), isNotNull);
    expect(await ra.get(d2.id), isNull);
  });

  test('fusion : la version la plus récente gagne et l\'ancienne reste dans l\'historique', () async {
    final d = await ra.create(title: 'Doc');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await setDoc(a, d.id, content: 'A-ancien', at: 1000);
    await setDoc(b, d.id, content: 'B-nouveau', at: 2000);
    final r = await mergeSnapshot(a.db, await snap(b), lastSync: 5000); // rien modifié depuis la dernière synchro
    expect(r.updated, 1);
    expect(r.conflicts, 0);
    expect((await docRow(a, d.id))['content'], 'B-nouveau');
    final v = await ra.versions(d.id);
    expect(v.map((e) => e.content), contains('A-ancien'));
  });

  test('fusion : un document local plus récent n\'est jamais écrasé', () async {
    final d = await ra.create(title: 'Doc');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await setDoc(a, d.id, content: 'A-recent', at: 3000);
    await setDoc(b, d.id, content: 'B-ancien', at: 1000);
    final r = await mergeSnapshot(a.db, await snap(b), lastSync: 5000);
    expect(r.updated, 0);
    expect((await docRow(a, d.id))['content'], 'A-recent');
  });

  test('conflit : modifié des deux côtés → les deux versions sont conservées', () async {
    final d = await ra.create(title: 'Bail');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await setDoc(a, d.id, content: 'version-A', at: 2000);
    await setDoc(b, d.id, content: 'version-B', at: 3000);
    final r = await mergeSnapshot(a.db, await snap(b), lastSync: 1000);
    expect(r.conflicts, 1);
    final all = await ra.list();
    expect(all.length, 2);
    expect((await docRow(a, d.id))['content'], 'version-B');
    final copy = all.firstWhere((e) => e.id != d.id);
    expect(copy.title, startsWith('Bail (conflit'));
    expect(await ra.loadContent(copy.id), 'version-A');
  });

  test('conflit inverse : la version distante plus ancienne est gardée en copie', () async {
    final d = await ra.create(title: 'Bail');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await setDoc(a, d.id, content: 'version-A', at: 3000);
    await setDoc(b, d.id, content: 'version-B', at: 2000);
    final r = await mergeSnapshot(a.db, await snap(b), lastSync: 1000);
    expect(r.conflicts, 1);
    expect((await docRow(a, d.id))['content'], 'version-A');
    final copy = (await ra.list()).firstWhere((e) => e.id != d.id);
    expect(await ra.loadContent(copy.id), 'version-B');
  });

  test('fusion répétée : idempotente (aucun doublon)', () async {
    await ra.create(title: 'Un');
    final s = await snap(a);
    await mergeSnapshot(b.db, s, lastSync: 0);
    final r = await mergeSnapshot(b.db, s, lastSync: 0);
    expect(r.changedAnything, isFalse);
    expect((await rb.list()).length, 1);
  });

  test('suppression définitive propagée, sans ressusciter', () async {
    final d = await ra.create(title: 'À supprimer');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await ra.delete(d.id);
    await ra.purge(d.id);
    final r = await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect(r.deleted, 1);
    expect(await rb.get(d.id), isNull);
    // l'autre sens ne le ressuscite pas
    await mergeSnapshot(a.db, await snap(b), lastSync: 0);
    expect(await ra.get(d.id), isNull);
  });

  test('corbeille et favori sont synchronisés', () async {
    final d = await ra.create(title: 'Doc');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await ra.setFavorite(d.id, true);
    await ra.delete(d.id);
    await mergeSnapshot(b.db, await snap(a), lastSync: 1 << 60);
    final row = await docRow(b, d.id);
    expect(row['favorite'], 1);
    expect(row['deleted_at'], isNotNull);
  });

  test('cachets/images : ajout et mise à jour', () async {
    final img = await AssetRepository(a.db)
        .add(kind: 'stamp', name: 'Cachet', bytes: Uint8List.fromList([9, 9]), width: 1, height: 1, spec: '{"v":1}');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect((await AssetRepository(b.db).get(img.id)), isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await AssetRepository(a.db).updateDesign(img.id,
        name: 'Cachet 2', bytes: Uint8List.fromList([7, 7, 7]), width: 1, height: 1, spec: '{"v":2}');
    final r = await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect(r.updated, 1);
    expect(await AssetRepository(b.db).loadSpec(img.id), '{"v":2}');
  });

  test('notes fusionnées', () async {
    final n = await NotesRepository(a.db).create();
    await NotesRepository(a.db).update(n.id, title: 'T', content: 'corps');
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect((await b.db.query('notes')).single['content'], 'corps');
  });

  test('restauration complète remplace tout', () async {
    await ra.create(title: 'Ancien');
    final s = await snap(a);
    await rb.create(title: 'Autre 1');
    await rb.create(title: 'Autre 2');
    await replaceAllWith(b.db, s);
    expect((await rb.list()).map((e) => e.title), ['Ancien']);
  });

  test('retour à une version précédente : l\'état actuel est gardé', () async {
    final d = await ra.create(title: 'Doc');
    await ra.saveContent(d.id, 'V1', snapshot: true);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await ra.saveContent(d.id, 'V2', snapshot: true);
    final vs = await ra.versions(d.id);
    expect(vs.first.content, 'V2');
    final v1 = vs.firstWhere((e) => e.content == 'V1');
    expect(await ra.restoreVersion(d.id, v1.id), 'V1');
    expect(await ra.loadContent(d.id), 'V1');
    expect((await ra.versions(d.id)).map((e) => e.content), containsAll(['V1', 'V2']));
  });

  test('service : sauvegarde de sécurité, restauration fusionnée, fichier de synchro', () async {
    final d = await ra.create(title: 'Doc A');
    final sa = BackupService(a);
    final sb = BackupService(b);
    final safe = Directory('${tmp.path}/safe');
    final bytes = await sa.createBackup();
    final rep = await sb.restoreMerge(bytes, safetyDir: safe);
    expect(rep.added, 1);
    expect(safe.listSync().length, 1);
    expect(await rb.get(d.id), isNotNull);
    // synchro par fichier : refuse son propre fichier
    expect(() => sa.syncFromFile(bytes, safetyDir: safe), throwsA(isA<BackupFormatException>()));
    await rb.create(title: 'Doc B');
    final r = await sa.syncFromFile(await sb.createBackup(), safetyDir: safe);
    expect(r.added, 1);
    expect(await sa.lastSync(), greaterThan(0));
  });

  test('synchro par dossier partagé : deux appareils convergent', () async {
    final folder = Directory('${tmp.path}/shared')..createSync();
    final sa = BackupService(a);
    final sb = BackupService(b);
    final d = await ra.create(title: 'Contrat');
    await ra.saveContent(d.id, 'texte-1');
    await sa.syncWithFolder(folder);
    final r1 = await sb.syncWithFolder(folder);
    expect(r1.added, 1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await rb.saveContent(d.id, 'texte-2-depuis-B');
    await sb.syncWithFolder(folder);
    final r2 = await sa.syncWithFolder(folder);
    expect(r2.updated, 1);
    expect(r2.conflicts, 0);
    expect(await ra.loadContent(d.id), 'texte-2-depuis-B');
    expect(folder.listSync().whereType<File>().length, 2);
  });

  test('sauvegarde automatique : une fois par jour, 7 conservées', () async {
    await ra.create(title: 'Doc');
    final s = BackupService(a);
    final dir = Directory('${tmp.path}/auto');
    await s.autoBackupIfDue(dir: dir);
    await s.autoBackupIfDue(dir: dir);
    expect((await s.listAutoBackups(dir: dir)).length, 1);
  });

  testWidgets('historique : liste les versions et renvoie celle choisie', (tester) async {
    final vs = [
      DocVersion('v2', '{}', DateTime(2026, 12, 15, 10, 30)),
      DocVersion('v1', '{}', DateTime(2026, 12, 14, 9, 5)),
    ];
    DocVersion? chosen;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
            onPressed: () async => chosen = await showVersionHistory(c, vs), child: const Text('ouvrir')),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('15/12/2026 10:30'), findsOneWidget);
    expect(find.text('14/12/2026 09:05'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('version-1')), matching: find.text('Restaurer')));
    await tester.pumpAndSettle();
    expect(chosen?.id, 'v1');
  });
}
