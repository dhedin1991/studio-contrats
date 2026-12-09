import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/editor/doc_controller.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';
import 'package:studio_contrats/features/signatures/signature_insert.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/signatures/signature_workshop_page.dart';
import 'package:studio_contrats/features/stamps/stamp_workshop_page.dart';

Future<int> inkPixels(Uint8List png) async {
  final img = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final d = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  var n = 0;
  for (var i = 3; i < d.lengthInBytes; i += 4) {
    if (d.getUint8(i) > 0) n++;
  }
  return n;
}

SignatureSpec scribble() => SignatureSpec(strokes: [
      [for (var i = 0; i < 40; i++) Offset(20.0 + i * 8, 80 + 40 * (i.isEven ? 1 : -1) * (i / 40))]
    ]);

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

  test('JSON : tracé, nom, fonction et date survivent à un aller-retour', () {
    final s = scribble()
      ..name = 'M. Dupont'
      ..role = 'Gérant'
      ..date = '09/12/2026'
      ..thickness = 5
      ..showLine = false;
    final b = SignatureSpec.decode(s.encode());
    expect(b.strokes.single.length, 40);
    expect([b.name, b.role, b.date, b.thickness, b.showLine], ['M. Dupont', 'Gérant', '09/12/2026', 5, false]);
  });

  test('Hauteur : chaque ligne de texte agrandit le bloc', () {
    final a = SignatureSpec();
    final b = SignatureSpec(name: 'X');
    final c = SignatureSpec(name: 'X', role: 'Y', date: 'Z');
    expect(b.totalHeight, greaterThan(a.totalHeight));
    expect(c.totalHeight, greaterThan(b.totalHeight));
    expect(SignatureSpec().hasInk, isFalse);
    expect(scribble().hasInk, isTrue);
  });

  testWidgets('Rendu PNG : le tracé et les textes ajoutent de l’encre', (tester) async {
    await tester.runAsync(() async {
      final blank = await renderSignaturePng(SignatureSpec(), pixelWidth: 400);
      final drawn = await renderSignaturePng(scribble(), pixelWidth: 400);
      final named = await renderSignaturePng(scribble()..name = 'M. Dupont'..role = 'Gérant', pixelWidth: 400);
      final a = await inkPixels(blank.bytes), b = await inkPixels(drawn.bytes), c = await inkPixels(named.bytes);
      expect(b, greaterThan(a));
      expect(c, greaterThan(b));
      expect(named.height, greaterThan(drawn.height));
    });
  });

  test('Dispositions : positions gauche < centre < droite et signatures au premier plan', () {
    final doc = DocController(DocModel());
    final recs = [
      for (var i = 0; i < 3; i++)
        AssetRecord(id: 's$i', kind: 'signature', name: 'S$i', width: 400, height: 200, createdAt: DateTime(2026))
    ];
    expect(insertSignatureLayout(doc, SignatureLayout.three, recs), 3);
    final els = doc.model.elements;
    expect(els.length, 3);
    expect(els[0].x, lessThan(els[1].x));
    expect(els[1].x, lessThan(els[2].x));
    expect(els.every((e) => e.front && e.kind == ElementKind.image), isTrue);
    expect(els.every((e) => e.y > doc.model.setup.pageHeight / 2), isTrue);
    expect(els[2].x + els[2].w, lessThanOrEqualTo(doc.model.setup.pageWidth));
    // laisser une position vide
    final d2 = DocController(DocModel());
    expect(insertSignatureLayout(d2, SignatureLayout.sideBySide, [null, recs[0]]), 1);
    expect(d2.model.elements.single.x, greaterThan(d2.model.setup.pageWidth / 2));
    doc.dispose();
    d2.dispose();
  });

  testWidgets('Atelier de signatures : tracer, refuser sans autorisation, enregistrer, rouvrir', (tester) async {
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

    final repo = AssetRepository(db.db);
    // sans autorisation : rien n'est enregistré
    await tester.tap(find.text('Enregistrer'));
    await settle(tester);
    expect((await tester.runAsync(() => repo.list(kind: 'signature')))!, isEmpty);

    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    await tester.pump(const Duration(milliseconds: 500));
    tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged!(true);
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await settleN(tester);
    final saved = (await tester.runAsync(() => repo.list(kind: 'signature')))!;
    expect(saved.length, 1);
    final specJson = (await tester.runAsync<String?>(() => repo.loadSpec(saved.single.id)))!;
    final spec = SignatureSpec.decode(specJson);
    expect(spec.strokes.length, 1);
    expect(spec.strokes.single.length, greaterThan(2));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });

  testWidgets('Atelier de cachets : modifier un texte met à jour l’aperçu et l’enregistrement', (tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = (await tester.runAsync(() => AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: Scaffold(body: StampWorkshopPage())),
    ));
    await settle(tester);

    expect(find.text('Atelier de cachets'), findsOneWidget);
    expect(find.text('MON ENTREPRISE'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'MON ENTREPRISE'), 'SARL EXEMPLE');
    await tester.pump();
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Ovale')).onSelected!(true);
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await settleN(tester);

    final repo = AssetRepository(db.db);
    final saved = (await tester.runAsync(() => repo.list(kind: 'stamp')))!;
    expect(saved.length, 1);
    expect(saved.single.width, greaterThan(saved.single.height));
    final json = (await tester.runAsync<String?>(() => repo.loadSpec(saved.single.id)))!;
    expect(json, contains('SARL EXEMPLE'));
    expect(json, contains('oval'));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });
}
