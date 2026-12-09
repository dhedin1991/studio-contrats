import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/engine/stamp.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';

Future<(int, int, int)> stats(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final img = (await codec.getNextFrame()).image;
  final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  var opaque = 0, transparent = 0;
  for (var i = 3; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i) > 0) {
      opaque++;
    } else {
      transparent++;
    }
  }
  return (img.width, opaque, transparent);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('JSON : le dessin d’un cachet survit à un aller-retour', () {
    final s = StampSpec.starter()
      ..shape = StampShape.oval
      ..colorValue = 0xFFB3261E
      ..border = 6
      ..opacity = 0.7
      ..rotation = 12
      ..logoAssetId = 'logo1';
    final b = StampSpec.decode(s.encode());
    expect(b.shape, StampShape.oval);
    expect(b.colorValue, 0xFFB3261E);
    expect([b.border, b.opacity, b.rotation], [6, 0.7, 12]);
    expect(b.logoAssetId, 'logo1');
    expect(b.texts.length, 3);
    expect(b.texts[0].mode, TextMode.arcTop);
    expect(b.texts[1].mode, TextMode.arcBottom);
    expect(b.texts[0].text, 'MON ENTREPRISE');
  });

  test('Proportions : cercle et carré restent réguliers, la rotation agrandit la boîte', () {
    expect(StampSpec(shape: StampShape.circle, aspect: 2).ratio, 1);
    expect(StampSpec(shape: StampShape.rect).ratio, closeTo(1.6, 1e-9));
    final r = StampSpec(shape: StampShape.rect, rotation: 90);
    expect(r.boxSize.w, closeTo(r.flatSize.h, 1e-6));
  });

  testWidgets('Rendu PNG : transparent autour, encre à l’intérieur, les arcs de texte ajoutent de l’encre',
      (tester) async {
    await tester.runAsync(() async {
      final empty = StampSpec(texts: []);
      final withText = StampSpec.starter();
      final a = await renderStampPng(empty, pixelWidth: 400);
      final b = await renderStampPng(withText, pixelWidth: 400);
      expect(a.width, 400);
      expect(a.height, 400);
      final sa = await stats(a.bytes);
      final sb = await stats(b.bytes);
      expect(sa.$3, greaterThan(sa.$2 ~/ 4), reason: 'le fond doit rester transparent');
      expect(sa.$2, greaterThan(500), reason: 'le contour doit être dessiné');
      expect(sb.$2, greaterThan(sa.$2), reason: 'les textes ajoutent de l’encre');
      final oval = await renderStampPng(StampSpec(shape: StampShape.oval, texts: []), pixelWidth: 600);
      expect(oval.height, 400);
    });
  });

  testWidgets('Transparence : un cachet à 40 % est moins opaque que le même à 100 %', (tester) async {
    await tester.runAsync(() async {
      final full = await renderStampPng(StampSpec(texts: []), pixelWidth: 300);
      final faint = await renderStampPng(StampSpec(opacity: 0.4, texts: []), pixelWidth: 300);
      Future<int> maxAlpha(Uint8List png) async {
        final img = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
        final d = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        var m = 0;
        for (var i = 3; i < d.lengthInBytes; i += 4) {
          if (d.getUint8(i) > m) m = d.getUint8(i);
        }
        return m;
      }

      expect(await maxAlpha(full.bytes), 255);
      expect(await maxAlpha(faint.bytes), inInclusiveRange(90, 115));
    });
  });

  testWidgets('Bibliothèque : enregistrer, rouvrir et modifier un cachet', (tester) async {
    await tester.runAsync(() async {
      final db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      final repo = AssetRepository(db.db);
      final spec = StampSpec.starter();
      final r = await renderStampPng(spec, pixelWidth: 300);
      final rec = await repo.add(
          kind: 'stamp', name: 'Cachet A', bytes: r.bytes, width: r.width, height: r.height, spec: spec.encode());
      expect((await repo.list(kind: 'stamp')).length, 1);
      final loaded = StampSpec.decode((await repo.loadSpec(rec.id))!);
      expect(loaded.texts.first.text, 'MON ENTREPRISE');

      loaded.texts.first.text = 'AUTRE NOM';
      loaded.shape = StampShape.rect;
      final r2 = await renderStampPng(loaded, pixelWidth: 300);
      await repo.updateDesign(rec.id,
          name: 'Cachet B', bytes: r2.bytes, width: r2.width, height: r2.height, spec: loaded.encode());
      final again = (await repo.get(rec.id))!;
      expect(again.name, 'Cachet B');
      expect(again.height, r2.height);
      expect(again.height, lessThan(again.width));
      expect(StampSpec.decode((await repo.loadSpec(rec.id))!).texts.first.text, 'AUTRE NOM');
      expect((await repo.loadBytes(rec.id))!.length, r2.bytes.length);
      await db.db.close();
    });
  });

  test('Migration v4 → v5 : la vraie mise à jour ajoute spec sans perdre les images', () async {
    final dir = await Directory.systemTemp.createTemp('mig');
    final path = '${dir.path}/old.db';
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(version: 4, onCreate: (d, v) async {
      await d.execute("CREATE TABLE assets (id TEXT PRIMARY KEY, kind TEXT NOT NULL, name TEXT NOT NULL, mime TEXT NOT NULL DEFAULT '', bytes BLOB NOT NULL, width INTEGER NOT NULL DEFAULT 0, height INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL)");
      await d.insert('assets', {'id': 'x', 'kind': 'image', 'name': 'n', 'bytes': Uint8List(3), 'created_at': 1});
    }));
    await old.close();
    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    final repo = AssetRepository(db.db);
    expect((await repo.get('x'))!.name, 'n');
    expect(await repo.loadSpec('x'), isNull);
    await repo.updateDesign('x', name: 'n2', bytes: Uint8List(4), width: 1, height: 1, spec: '{}');
    expect(await repo.loadSpec('x'), '{}');
    await db.db.close();
    await dir.delete(recursive: true);
  });
}
