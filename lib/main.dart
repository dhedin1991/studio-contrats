import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app.dart';
import 'core/db/app_database.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  final db = await AppDatabase.open();
  final theme = parseThemeMode(await db.getSetting('theme'));
  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      initialThemeModeProvider.overrideWithValue(theme),
    ],
    child: const StudioApp(),
  ));
}
