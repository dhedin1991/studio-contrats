import 'dart:io';
import 'sync/backup_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app.dart';
import 'core/db/app_database.dart';
import 'core/providers.dart';
import 'features/security/security_providers.dart';
import 'features/security/security_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  final db = await AppDatabase.open();
  final settings = await AppSettings.load(db);
  final security = await SecurityService(db).load();
  BackupService(db).autoBackupIfDue(); // sauvegarde de sécurité quotidienne, sans attendre
  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
      initialSecurityProvider.overrideWithValue(security),
    ],
    child: const StudioApp(),
  ));
}
