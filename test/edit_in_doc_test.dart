import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/engine/stamp_presets.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';
import 'package:studio_contrats/features/signatures/signature_workshop_page.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_workshop_page.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> settleN(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await settle(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('Un cachet issu d’un modèle se rouvre depuis un document et se modifie sur place', (tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = (await tester.runAsync(() => AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    final repo = AssetRepository(db.db);
    // cachet issu d'un modèle, enregistré dans la bibliothèque
    final preset = kStampPresets.firstWhere((p) => p.id == 'rond-officiel').build();
    final r = (await tester.runAsync(() => renderStampPng(preset)))!;
    final rec = (await tester.runAsync(() => repo.add(
        kind: 'stamp', name: 'Mon rond', bytes: r.bytes, width: r.width, height: r.height, mime: 'image/png', spec: preset.encode())))!;
    final before = (await tester.runAsync(() => repo.loadBytes(rec.id)))!;

    String? saved;
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(home: Scaffold(body: StampWorkshopPage(editAssetId: rec.id, onSaved: (v) => saved = v))),
    ));
    await settleN(tester, 4);

    // les textes du modèle sont bien là et modifiables
    expect(find.text('NOM DE L’ENTREPRISE'), findsWidgets);
    final field = find.widgetWithText(TextField, 'DIRECTION');
    await tester.scrollUntilVisible(field, 200,
        scrollable: find.descendant(of: find.byKey(const ValueKey(1)), matching: find.byType(Scrollable)).first);
    await tester.enterText(field, 'COMPTABILITÉ');
    await tester.pump();
    await tester.tap(find.text('Mettre à jour'));
    await settleN(tester);

    expect(saved, rec.id, reason: 'le même cachet est mis à jour');
    final json = (await tester.runAsync<String?>(() => repo.loadSpec(rec.id)))!;
    expect(json, contains('COMPTABILITÉ'));
    final after = (await tester.runAsync(() => repo.loadBytes(rec.id)))!;
    expect(after.length, isNot(before.length), reason: 'le dessin a été régénéré');
    expect((await tester.runAsync(() => repo.list(kind: 'stamp')))!.length, 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });

  testWidgets('Une signature enregistrée se rouvre depuis un document par son identifiant', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = (await tester.runAsync(() => AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: Scaffold(body: SignatureWorkshopPage())),
    ));
    await settle(tester);
    final pad = find.byKey(const Key('signature-pad'));
    final g = await tester.startGesture(tester.getTopLeft(pad) + const Offset(30, 60));
    await g.moveBy(const Offset(60, 20));
    await g.moveBy(const Offset(60, -30));
    await g.up();
    await tester.pump();
    tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged!(true);
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await settleN(tester);
    final repo = AssetRepository(db.db);
    final rec = (await tester.runAsync(() => repo.list(kind: 'signature')))!.single;

    String? saved;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(home: Scaffold(body: SignatureWorkshopPage(editAssetId: rec.id, onSaved: (v) => saved = v))),
    ));
    await settleN(tester, 4);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du signataire'), 'Marlène A.');
    await tester.pump();
    await tester.tap(find.text('Mettre à jour'));
    await settleN(tester);
    expect(saved, rec.id);
    final spec = (await tester.runAsync<String?>(() => repo.loadSpec(rec.id)))!;
    expect(spec, contains('Marlène A.'));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });
}
