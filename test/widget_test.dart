import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/app.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/features/security/security_providers.dart';
import 'package:studio_contrats/features/security/security_service.dart';

Future<void> finish(WidgetTester tester) async {
  await settle(tester);
  await tester.pumpWidget(const SizedBox());
  await settle(tester);
  await tester.pump(const Duration(seconds: 2));
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  sqfliteFfiInit();

  testWidgets('démarrage : navigateur et onglet tableau de bord', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = (await tester.runAsync(() => AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const StudioApp(),
    ));
    await tester.pump();

    expect(find.text('Studio Contrats'), findsWidgets);
    expect(find.text('Mes contrats'), findsWidgets);
    expect(find.text('Images'), findsWidgets);

    await tester.tap(find.text('Paramètres').first);
    await tester.pump();
    expect(find.textContaining('Thème'), findsWidgets);
    await finish(tester);
  });

  testWidgets('verrou : écran de connexion, erreur puis déverrouillage', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = (await tester.runAsync(() => AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    final svc = SecurityService(db, iterations: 20);
    await tester.runAsync(() => svc.setCredentials('marlene', 'secret123'));
    final cfg = await tester.runAsync(svc.load);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        securityServiceProvider.overrideWithValue(svc),
        initialSecurityProvider.overrideWithValue(cfg!),
      ],
      child: const StudioApp(),
    ));
    await tester.pump();
    expect(find.text('Connexion requise'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('lock-pass')), 'faux');
    await tester.tap(find.byKey(const ValueKey('lock-submit')));
    await settle(tester);
    expect(find.text('Identifiant ou mot de passe incorrect.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('lock-pass')), 'secret123');
    await tester.tap(find.byKey(const ValueKey('lock-submit')));
    await settle(tester);
    expect(find.text('Connexion requise'), findsNothing);
    await finish(tester);
  });

  testWidgets('menus et barre de recherche présents', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = (await tester.runAsync(() => AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath)))!;
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const StudioApp(),
    ));
    await tester.pump();
    for (final m in ['Fichier', 'Affichage', 'Fenêtre', 'Outils', 'Aide']) {
      expect(find.text(m), findsOneWidget, reason: m);
    }
    expect(find.byType(TextField), findsWidgets);
    expect(find.byTooltip('Mosaïque'), findsOneWidget);
    expect(find.byTooltip('Tout fermer'), findsOneWidget);
    await finish(tester);
  });
}
