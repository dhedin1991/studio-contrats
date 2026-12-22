import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/features/contacts/contact_repository.dart';
import 'package:studio_contrats/sync/snapshot.dart';

void main() {
  sqfliteFfiInit();

  late Directory tmp;
  late AppDatabase a, b;
  late ContactRepository ra, rb;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('contacts_test');
    a = await AppDatabase.open(factory: databaseFactoryFfi, path: '${tmp.path}/a.db');
    b = await AppDatabase.open(factory: databaseFactoryFfi, path: '${tmp.path}/b.db');
    ra = ContactRepository(a.db);
    rb = ContactRepository(b.db);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    tmp.deleteSync(recursive: true);
  });

  Future<Snapshot> snap(AppDatabase d) => exportSnapshot(d.db, deviceId: 'x');

  test('enregistrer, retrouver, modifier et rechercher un contact', () async {
    final c = ra.blank()
      ..name = 'Claire Martin'
      ..company = 'Atelier Lumière'
      ..email = 'claire@exemple.fr'
      ..iban = 'FR76 3000 6000 0112 3456 7890 189';
    await ra.save(c);
    final all = await ra.list();
    expect(all.length, 1);
    expect(all.single.displayName, 'Atelier Lumière');
    expect(all.single.iban, startsWith('FR76'));
    expect((await ra.list(query: 'claire')).length, 1);
    expect((await ra.list(query: 'inconnu')), isEmpty);
    expect((await ra.list(kind: 'fournisseur')), isEmpty);
    c.phone = '+33 1 00 00 00 00';
    await ra.save(c);
    final again = await ra.list();
    expect(again.length, 1, reason: 'une modification ne crée pas de doublon');
    expect(again.single.phone, '+33 1 00 00 00 00');
  });

  test('synchronisation : le contact arrive sur l’autre appareil, la modification la plus récente gagne', () async {
    final c = ra.blank()..name = 'Paul Durand';
    await ra.save(c);
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect((await rb.list()).single.name, 'Paul Durand');

    // modification sur l'appareil A, plus récente
    await Future<void>.delayed(const Duration(milliseconds: 5));
    c.email = 'paul@exemple.fr';
    await ra.save(c);
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect((await rb.list()).single.email, 'paul@exemple.fr');

    // suppression sur A : propagée à B
    await ra.delete(c.id);
    await mergeSnapshot(b.db, await snap(a), lastSync: 0);
    expect(await rb.list(), isEmpty);
  });

  test('restauration complète : les contacts sont repris', () async {
    await ra.save(ra.blank()..name = 'Alice');
    await replaceAllWith(b.db, await snap(a));
    expect((await rb.list()).single.name, 'Alice');
  });
}
