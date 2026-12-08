import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/app.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';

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
    expect(find.text("Bibliothèque d'images"), findsWidgets);

    await tester.tap(find.text('Paramètres').first);
    await tester.pump();
    expect(find.textContaining('Thème'), findsWidgets);
  });
}
