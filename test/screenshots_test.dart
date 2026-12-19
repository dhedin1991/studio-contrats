import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/app.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/engine/signature_presets.dart';
import 'package:studio_contrats/engine/stamp_presets.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/features/assets/asset_repository.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';
import 'package:studio_contrats/features/workspace/workspace_controller.dart';
import 'package:studio_contrats/features/workspace/workspace_models.dart';

void dump(String name, Uint8List bytes) {
  Directory('test_out').createSync(recursive: true);
  File('test_out/$name').writeAsBytesSync(bytes);
  final b64 = base64Encode(bytes);
  const n = 3000;
  final parts = (b64.length / n).ceil();
  for (var i = 0; i < parts; i++) {
    // ignore: avoid_print
    print('@@FILE $name $i $parts ${b64.substring(i * n, (i + 1) * n > b64.length ? b64.length : (i + 1) * n)}');
  }
}

Future<void> loadUiFonts() async {
  final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  try {
    await icons.load();
  } catch (_) {}
  // L'interface utilise la police du système ; en test on lui donne une vraie police lisible.
  for (final family in ['Roboto', 'Segoe UI', 'Carlito', 'Caladea', 'LiberationSans', 'LiberationSerif']) {
    final base = switch (family) {
      'Roboto' || 'Segoe UI' => 'Carlito',
      _ => family,
    };
    final loader = FontLoader(family);
    for (final s in ['Regular', 'Bold', 'Italic', 'BoldItalic']) {
      loader.addFont(rootBundle.load('assets/fonts/$base-$s.ttf'));
    }
    await loader.load();
  }
}

Future<void> settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  sqfliteFfiInit();
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppDatabase> seed(WidgetTester tester) async {
    final db = (await tester.runAsync(() => AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    await tester.runAsync(() async {
      await loadUiFonts();
      final repo = DocumentRepository(db.db);
      final specs = [
        ('Contrat de prêt avec intérêts — M. Adjovi', 'pret-interets', 'prestige', 'marine', 'contrat'),
        ('Contrat de prestation — Refonte site', 'prestation', 'moderne', 'emeraude', 'contrat'),
        ('Convention de partenariat — Atelier Bénin', 'convention-partenariat', 'institution', 'bordeaux', 'contrat'),
        ('Contrat de travail CDD — Assistante', 'cdd', 'classique', 'anthracite', 'contrat'),
        ('Mise en demeure — facture impayée', 'mise-en-demeure', 'minimal', 'royal', 'courrier'),
      ];
      DocumentRecord? first;
      for (final s in specs) {
        final t = templateById(s.$2);
        if (t == null) continue;
        final d = await repo.create(title: s.$1, category: s.$5);
        final m = buildTemplate(t, designId: s.$3, paletteId: s.$4, withHeader: true, now: DateTime(2026, 12, 15));
        m.header
          ..enabled = true
          ..company = 'MARLÈNE & ASSOCIÉS'
          ..address = '12 rue des Palmiers, Cotonou'
          ..phone = '+229 01 00 00 00'
          ..email = 'contact@exemple.bj';
        m.fields.addAll({
          'partie_1': 'Marlène A.',
          'partie_2': 'M. Adjovi K.',
          'adresse_partie_1': '3 avenue du Port, Porto-Novo',
          'adresse_partie_2': '12 rue des Palmiers, Cotonou',
          'montant': '500 000 FCFA',
          'lieu': 'Cotonou',
          'numero_contrat': '2026-014',
        });
        await repo.saveContent(d.id, m.toJsonString());
        first ??= d;
      }
      final docs = await repo.list();
      if (docs.length > 1) await repo.setFavorite(docs[1].id, true);
      final assets = AssetRepository(db.db);
      for (final p in kStampPresets.take(5)) {
        final spec = p.build();
        final r = await renderStampPng(spec, pixelWidth: 400);
        await assets.add(kind: 'stamp', name: p.name, bytes: r.bytes, width: r.width, height: r.height, spec: spec.encode());
      }
      for (final p in kSignaturePresets.take(3)) {
        final spec = SignatureSpec(name: 'Marlène A.', role: 'Directrice', date: '15/12/2026');
        spec.strokes.add([
          for (var i = 0; i <= 40; i++) Offset(30 + i * 8.0, 80 + 30 * (i.isEven ? 1 : -1) * (1 - i / 45))
        ]);
        p.applyTo(spec);
        final r = await renderSignaturePng(spec, pixelWidth: 400);
        await assets.add(kind: 'signature', name: p.name, bytes: r.bytes, width: r.width, height: r.height, spec: spec.encode());
      }
    });
    return db;
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String name, {double scale = 1.0}) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final png = await tester.runAsync(() async {
      final img = await boundary.toImage(pixelRatio: scale);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    dump(name, png!);
  }

  Future<ProviderContainer> start(WidgetTester tester, AppDatabase db, GlobalKey key) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: RepaintBoundary(key: key, child: const StudioApp()),
    ));
    await settle(tester);
    return ProviderScope.containerOf(tester.element(find.byType(StudioApp)));
  }

  testWidgets('Captures : ordinateur Windows', (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = await seed(tester);
    final key = GlobalKey();
    final c = await start(tester, db, key);
    final ws = c.read(workspaceProvider.notifier);

    await shot(tester, key, 'pc_01_tableau_de_bord.png');

    final docs = (await tester.runAsync(() => DocumentRepository(db.db).list()))!;
    ws.openSection(Section.editor, docId: docs.last.id, title: docs.last.title);
    await settle(tester, 10);
    await shot(tester, key, 'pc_02_editeur_contrat.png');

    for (final e in [
      (Section.templates, 'pc_03_modeles.png'),
      (Section.stamps, 'pc_04_cachets.png'),
      (Section.signatures, 'pc_05_signatures.png'),
      (Section.backup, 'pc_06_sauvegarde.png'),
      (Section.settings, 'pc_07_parametres.png'),
    ]) {
      ws.openSection(e.$1);
      await settle(tester, 8);
      await shot(tester, key, e.$2);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });

  testWidgets('Captures : téléphone Android', (tester) async {
    tester.view.physicalSize = const Size(412, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = await seed(tester);
    final key = GlobalKey();
    final c = await start(tester, db, key);
    final ws = c.read(workspaceProvider.notifier);
    await shot(tester, key, 'tel_01_tableau_de_bord.png', scale: 2);

    final docs = (await tester.runAsync(() => DocumentRepository(db.db).list()))!;
    ws.openSection(Section.editor, docId: docs.last.id, title: docs.last.title);
    await settle(tester, 10);
    await shot(tester, key, 'tel_02_editeur.png', scale: 2);

    ws.openSection(Section.stamps);
    await settle(tester, 8);
    await shot(tester, key, 'tel_03_cachets.png', scale: 2);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(db.close);
  });
}
