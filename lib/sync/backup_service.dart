import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/db/app_database.dart';
import '../core/ids.dart';
import 'snapshot.dart';

/// Sauvegarde, restauration et synchronisation par fichier. Tout fonctionne hors connexion.
class BackupService {
  BackupService(this._app);

  final AppDatabase _app;
  Database get _db => _app.db;

  Future<String> deviceId() async {
    var id = await _app.getSetting('device_id');
    if (id == null || id.isEmpty) {
      id = newId();
      await _app.setSetting('device_id', id);
    }
    return id;
  }

  Future<int> lastSync() async => int.tryParse(await _app.getSetting('sync_last') ?? '') ?? 0;
  Future<void> _setLastSync(int ts) => _app.setSetting('sync_last', '$ts');

  Future<Uint8List> createBackup() async =>
      encodeSnapshot(await exportSnapshot(_db, deviceId: await deviceId()));

  /// Aperçu d'un fichier avant de l'appliquer.
  Snapshot inspect(Uint8List data) => decodeSnapshot(data);

  /// Ajoute le contenu de la sauvegarde sans rien écraser de plus récent.
  Future<MergeReport> restoreMerge(Uint8List data, {Directory? safetyDir}) async {
    final s = decodeSnapshot(data);
    await writeSafetyBackup(dir: safetyDir);
    return mergeSnapshot(_db, s, lastSync: 1 << 60);
  }

  /// Remplace tout. Une sauvegarde de sécurité est créée d'abord.
  Future<String?> restoreReplace(Uint8List data, {Directory? safetyDir}) async {
    final s = decodeSnapshot(data);
    final saved = await writeSafetyBackup(dir: safetyDir);
    await replaceAllWith(_db, s);
    return saved;
  }

  // ---------------------------------------------------------------- sauvegardes automatiques

  Future<Directory> _autoDir(Directory? dir) async {
    if (dir != null) return dir;
    return Directory(p.join(_app.db.path.isEmpty ? Directory.systemTemp.path : p.dirname(_app.db.path), 'sauvegardes'));
  }

  /// Écrit une sauvegarde de sécurité (conserve les 7 plus récentes).
  Future<String?> writeSafetyBackup({Directory? dir, int keep = 7}) async {
    try {
      final d = await _autoDir(dir);
      await d.create(recursive: true);
      final now = DateTime.now();
      final name =
          'auto-${now.year}${_t(now.month)}${_t(now.day)}-${_t(now.hour)}${_t(now.minute)}${_t(now.second)}.$kBackupExtension';
      final f = File(p.join(d.path, name));
      await f.writeAsBytes(await createBackup(), flush: true);
      final all = d
          .listSync()
          .whereType<File>()
          .where((x) => p.basename(x.path).startsWith('auto-') && x.path.endsWith('.$kBackupExtension'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      for (final old in all.skip(keep)) {
        try {
          old.deleteSync();
        } catch (_) {}
      }
      return f.path;
    } catch (_) {
      return null; // une sauvegarde automatique ne doit jamais bloquer l'application
    }
  }

  /// Sauvegarde automatique au plus une fois par jour.
  Future<void> autoBackupIfDue({Directory? dir}) async {
    final last = int.tryParse(await _app.getSetting('auto_backup_last') ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - last < const Duration(hours: 20).inMilliseconds) return;
    final hasData = (Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM documents')) ?? 0) > 0;
    if (!hasData) return;
    if (await writeSafetyBackup(dir: dir) != null) await _app.setSetting('auto_backup_last', '$now');
  }

  Future<List<File>> listAutoBackups({Directory? dir}) async {
    final d = await _autoDir(dir);
    if (!d.existsSync()) return [];
    return d.listSync().whereType<File>().where((x) => x.path.endsWith('.$kBackupExtension')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  // ---------------------------------------------------------------- synchronisation par fichier

  /// Reçoit le fichier de synchronisation d'un autre appareil (envoyé par e-mail, WhatsApp, clé USB…).
  Future<MergeReport> syncFromFile(Uint8List data, {Directory? safetyDir}) async {
    final s = decodeSnapshot(data);
    if (s.deviceId == await deviceId()) {
      throw BackupFormatException('Ce fichier vient de cet appareil. Importez celui de l\'autre appareil.');
    }
    await writeSafetyBackup(dir: safetyDir);
    final r = await mergeSnapshot(_db, s, lastSync: await lastSync());
    await _setLastSync(DateTime.now().millisecondsSinceEpoch);
    await _app.setSetting('sync_report', r.summary);
    return r;
  }

  // ---------------------------------------------------------------- synchronisation par dossier

  /// Synchronise via un dossier partagé (OneDrive, Google Drive, Dropbox, clé USB…).
  /// Chaque appareil y dépose son fichier et fusionne ceux des autres.
  Future<MergeReport> syncWithFolder(Directory folder) async {
    if (!folder.existsSync()) throw FileSystemException('Dossier introuvable', folder.path);
    final me = await deviceId();
    final total = MergeReport();
    final last = await lastSync();
    for (final f in folder.listSync().whereType<File>()) {
      final base = p.basename(f.path);
      if (!base.startsWith('studio-') || !base.endsWith('.$kBackupExtension')) continue;
      if (base == 'studio-$me.$kBackupExtension') continue;
      try {
        final r = await mergeSnapshot(_db, decodeSnapshot(await f.readAsBytes()), lastSync: last);
        total
          ..added += r.added
          ..updated += r.updated
          ..conflicts += r.conflicts
          ..deleted += r.deleted
          ..unchanged += r.unchanged;
      } on BackupFormatException catch (e) {
        total.notes.add('$base : $e');
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final tmp = File(p.join(folder.path, 'studio-$me.$kBackupExtension.tmp'));
    await tmp.writeAsBytes(await createBackup(), flush: true);
    await tmp.rename(p.join(folder.path, 'studio-$me.$kBackupExtension'));
    await _setLastSync(now);
    await _app.setSetting('sync_folder', folder.path);
    await _app.setSetting('sync_report', total.summary);
    return total;
  }
}

String _t(int n) => n.toString().padLeft(2, '0');
