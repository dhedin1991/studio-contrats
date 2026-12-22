import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:sqflite/sqflite.dart';

import '../core/ids.dart';

/// Format d'échange entre appareils et de sauvegarde : un fichier .studiobackup (zip)
/// contenant data.json + les images. Les réglages de sécurité (mot de passe, empreinte)
/// n'y sont JAMAIS inclus.
const kBackupFormat = 1;
const kBackupExtension = 'studiobackup';

class Snapshot {
  Snapshot({required this.deviceId, required this.createdAt, required this.tables, required this.assetBytes});

  final String deviceId;
  final int createdAt;

  /// Lignes de chaque table (sans les octets des images).
  final Map<String, List<Map<String, Object?>>> tables;

  /// Octets des images, par identifiant.
  final Map<String, Uint8List> assetBytes;

  int get documentCount => tables['documents']?.where((r) => r['deleted_at'] == null).length ?? 0;
  int get assetCount => tables['assets']?.length ?? 0;
}

const _tableNames = ['documents', 'document_versions', 'notes', 'assets', 'header_presets', 'user_templates', 'contacts', 'tombstones'];

/// Lit toutes les données utilisateur de la base.
Future<Snapshot> exportSnapshot(Database db, {required String deviceId, int? now}) async {
  final tables = <String, List<Map<String, Object?>>>{};
  final bytes = <String, Uint8List>{};
  for (final t in _tableNames) {
    final rows = await db.query(t);
    tables[t] = [
      for (final r in rows)
        {
          for (final e in r.entries)
            if (!(t == 'assets' && e.key == 'bytes')) e.key: e.value,
        }
    ];
    if (t == 'assets') {
      for (final r in rows) {
        final b = r['bytes'];
        if (b is Uint8List) bytes[r['id'] as String] = b;
      }
    }
  }
  return Snapshot(
      deviceId: deviceId,
      createdAt: now ?? DateTime.now().millisecondsSinceEpoch,
      tables: tables,
      assetBytes: bytes);
}

Uint8List encodeSnapshot(Snapshot s) {
  final a = Archive();
  final json = utf8.encode(jsonEncode({
    'format': kBackupFormat,
    'app': 'studio-contrats',
    'device': s.deviceId,
    'createdAt': s.createdAt,
    'tables': s.tables,
  }));
  a.addFile(ArchiveFile('data.json', json.length, json));
  for (final e in s.assetBytes.entries) {
    a.addFile(ArchiveFile('assets/${e.key}', e.value.length, e.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}

class BackupFormatException implements Exception {
  BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

Snapshot decodeSnapshot(Uint8List data) {
  final Archive a;
  try {
    a = ZipDecoder().decodeBytes(data);
  } catch (_) {
    throw BackupFormatException("Ce fichier n'est pas une sauvegarde Studio Contrats.");
  }
  final f = a.findFile('data.json');
  if (f == null) throw BackupFormatException("Ce fichier n'est pas une sauvegarde Studio Contrats.");
  final Map<String, dynamic> j;
  try {
    j = jsonDecode(utf8.decode(f.content as List<int>)) as Map<String, dynamic>;
  } catch (_) {
    throw BackupFormatException('Sauvegarde illisible ou abîmée.');
  }
  if (j['app'] != 'studio-contrats') {
    throw BackupFormatException("Ce fichier n'est pas une sauvegarde Studio Contrats.");
  }
  final fmt = (j['format'] as num?)?.toInt() ?? 0;
  if (fmt > kBackupFormat) {
    throw BackupFormatException(
        "Cette sauvegarde vient d'une version plus récente de l'application. Mettez l'application à jour.");
  }
  final tables = <String, List<Map<String, Object?>>>{};
  final raw = (j['tables'] as Map?) ?? {};
  for (final t in _tableNames) {
    tables[t] = [for (final r in (raw[t] as List? ?? const [])) Map<String, Object?>.from(r as Map)];
  }
  final bytes = <String, Uint8List>{};
  for (final e in a.files) {
    if (e.isFile && e.name.startsWith('assets/')) {
      bytes[e.name.substring(7)] = Uint8List.fromList(e.content as List<int>);
    }
  }
  return Snapshot(
      deviceId: (j['device'] as String?) ?? '',
      createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
      tables: tables,
      assetBytes: bytes);
}

/// Résultat d'une fusion, présenté à l'utilisateur.
class MergeReport {
  int added = 0;
  int updated = 0;
  int conflicts = 0;
  int deleted = 0;
  int unchanged = 0;
  final List<String> notes = [];

  bool get changedAnything => added + updated + conflicts + deleted > 0;

  String get summary {
    final p = <String>[];
    if (added > 0) p.add('$added ajouté${added > 1 ? 's' : ''}');
    if (updated > 0) p.add('$updated mis à jour');
    if (deleted > 0) p.add('$deleted supprimé${deleted > 1 ? 's' : ''}');
    if (conflicts > 0) p.add('$conflicts conflit${conflicts > 1 ? 's' : ''} conservé${conflicts > 1 ? 's' : ''} en copie');
    return p.isEmpty ? 'Déjà à jour' : p.join(', ');
  }
}

String _two(int n) => n.toString().padLeft(2, '0');
String _stamp(DateTime d) => '${_two(d.day)}/${_two(d.month)} ${_two(d.hour)}:${_two(d.minute)}';

/// Fusionne [remote] dans la base locale. Règles (aucune donnée n'est perdue en silence) :
/// - élément absent ici → ajouté ;
/// - le plus récent gagne ; si les DEUX côtés ont changé depuis [lastSync], l'autre version
///   est gardée dans une copie « (conflit …) » ;
/// - avant d'être remplacé, un document local garde son ancien contenu dans l'historique ;
/// - une suppression distante ne supprime un élément local que s'il n'a pas été modifié après.
/// [lastSync] = 0 si inconnu, ou une très grande valeur pour une simple restauration sans copies de conflit.
Future<MergeReport> mergeSnapshot(Database db, Snapshot remote, {required int lastSync, int? now}) async {
  final report = MergeReport();
  final ts = now ?? DateTime.now().millisecondsSinceEpoch;
  await db.transaction((txn) async {
    // --- suppressions distantes + locales (pour ne pas ressusciter)
    final localTomb = {
      for (final r in await txn.query('tombstones')) '${r['kind']}/${r['id']}': (r['deleted_at'] as num).toInt()
    };
    final remoteTomb = {
      for (final r in remote.tables['tombstones']!) '${r['kind']}/${r['id']}': (r['deleted_at'] as num).toInt()
    };

    bool deadRemotely(String kind, String id, int localUpdated) {
      final d = remoteTomb['$kind/$id'];
      return d != null && d >= localUpdated;
    }

    bool deadLocally(String kind, String id, int remoteUpdated) {
      final d = localTomb['$kind/$id'];
      return d != null && d >= remoteUpdated;
    }

    // --- documents
    final localDocs = {for (final r in await txn.query('documents')) r['id'] as String: r};
    for (final r in remote.tables['documents']!) {
      final id = r['id'] as String;
      final rUp = (r['updated_at'] as num).toInt();
      final l = localDocs[id];
      if (l == null) {
        if (deadLocally('document', id, rUp)) continue;
        await txn.insert('documents', _docRow(r));
        report.added++;
        continue;
      }
      final lUp = (l['updated_at'] as num).toInt();
      final same = l['content'] == r['content'] &&
          l['title'] == r['title'] &&
          l['favorite'] == r['favorite'] &&
          l['status'] == r['status'] &&
          l['deleted_at'] == r['deleted_at'];
      if (same) {
        report.unchanged++;
        continue;
      }
      final localChanged = lUp > lastSync;
      final remoteChanged = rUp > lastSync;
      if (rUp > lUp) {
        if (localChanged && remoteChanged && l['content'] != r['content']) {
          await _insertConflictCopy(txn, l, ts, 'conflit');
          report.conflicts++;
        } else {
          await _keepVersion(txn, l, ts);
        }
        await txn.update('documents', _docRow(r, withId: false), where: 'id = ?', whereArgs: [id]);
        report.updated++;
      } else if (lUp > rUp) {
        if (localChanged && remoteChanged && l['content'] != r['content']) {
          await _insertConflictCopy(txn, r, ts, "version de l'autre appareil");
          report.conflicts++;
        } else {
          report.unchanged++;
        }
      } else {
        // même date mais contenus différents : on garde les deux
        if (l['content'] != r['content']) {
          await _insertConflictCopy(txn, r, ts, "version de l'autre appareil");
          report.conflicts++;
        } else {
          report.unchanged++;
        }
      }
    }

    // --- historique des versions (ajout seulement)
    final haveDocs = {for (final r in await txn.query('documents', columns: ['id'])) r['id'] as String};
    for (final r in remote.tables['document_versions']!) {
      if (!haveDocs.contains(r['document_id'])) continue;
      await txn.insert('document_versions', {
        'id': r['id'],
        'document_id': r['document_id'],
        'content': r['content'],
        'created_at': r['created_at'],
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    // --- notes
    final localNotes = {for (final r in await txn.query('notes')) r['id'] as String: r};
    for (final r in remote.tables['notes']!) {
      final id = r['id'] as String;
      final rUp = (r['updated_at'] as num).toInt();
      final l = localNotes[id];
      if (l == null) {
        if (deadLocally('note', id, rUp)) continue;
        await txn.insert('notes', {
          'id': id,
          'title': r['title'],
          'content': r['content'],
          'created_at': r['created_at'],
          'updated_at': rUp,
        });
        report.added++;
      } else if (rUp > (l['updated_at'] as num).toInt() && (l['content'] != r['content'] || l['title'] != r['title'])) {
        if ((l['updated_at'] as num).toInt() > lastSync && rUp > lastSync) {
          await txn.insert('notes', {
            'id': newId(),
            'title': '${l['title']} (conflit ${_stamp(DateTime.fromMillisecondsSinceEpoch(ts))})',
            'content': l['content'],
            'created_at': ts,
            'updated_at': ts,
          });
          report.conflicts++;
        }
        await txn.update('notes', {'title': r['title'], 'content': r['content'], 'updated_at': rUp},
            where: 'id = ?', whereArgs: [id]);
        report.updated++;
      }
    }

    // --- images, cachets, signatures
    final localAssets = {
      for (final r in await txn.query('assets', columns: ['id', 'updated_at'])) r['id'] as String: (r['updated_at'] as num).toInt()
    };
    for (final r in remote.tables['assets']!) {
      final id = r['id'] as String;
      final bytes = remote.assetBytes[id];
      if (bytes == null) continue;
      final rUp = ((r['updated_at'] ?? r['created_at']) as num).toInt();
      final row = {
        'id': id,
        'kind': r['kind'],
        'name': r['name'],
        'mime': r['mime'] ?? '',
        'bytes': bytes,
        'width': r['width'],
        'height': r['height'],
        'spec': r['spec'],
        'created_at': r['created_at'],
        'updated_at': rUp,
      };
      if (!localAssets.containsKey(id)) {
        if (deadLocally('asset', id, rUp)) continue;
        await txn.insert('assets', row);
        report.added++;
      } else if (rUp > localAssets[id]!) {
        await txn.update('assets', row, where: 'id = ?', whereArgs: [id]);
        report.updated++;
      }
    }

    // --- en-têtes et modèles personnels (ajout seulement)
    for (final (table, kind) in [('header_presets', 'header'), ('user_templates', 'template')]) {
      final have = {for (final r in await txn.query(table, columns: ['id'])) r['id'] as String};
      for (final r in remote.tables[table]!) {
        final id = r['id'] as String;
        if (have.contains(id)) continue;
        if (deadLocally(kind, id, (r['created_at'] as num).toInt())) continue;
        await txn.insert(table, Map<String, Object?>.from(r));
        report.added++;
      }
    }

    // --- contacts : la modification la plus récente gagne
    {
      final local = {for (final r in await txn.query('contacts', columns: ['id', 'updated_at'])) r['id'] as String: (r['updated_at'] as num).toInt()};
      for (final r in remote.tables['contacts']!) {
        final id = r['id'] as String;
        final rUp = (r['updated_at'] as num).toInt();
        if (!local.containsKey(id)) {
          if (deadLocally('contact', id, rUp)) continue;
          await txn.insert('contacts', Map<String, Object?>.from(r));
          report.added++;
        } else if (rUp > local[id]!) {
          await txn.update('contacts', Map<String, Object?>.from(r)..remove('id'), where: 'id = ?', whereArgs: [id]);
          report.updated++;
        }
      }
    }

    // --- appliquer les suppressions distantes
    for (final e in remoteTomb.entries) {
      final slash = e.key.indexOf('/');
      final kind = e.key.substring(0, slash);
      final id = e.key.substring(slash + 1);
      final table = switch (kind) {
        'document' => 'documents',
        'note' => 'notes',
        'asset' => 'assets',
        'header' => 'header_presets',
        'template' => 'user_templates',
        'contact' => 'contacts',
        _ => null,
      };
      if (table == null) continue;
      final rows = await txn.query(table, where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) continue;
      final up = rows.first['updated_at'] ?? rows.first['created_at'];
      if (deadRemotely(kind, id, (up as num).toInt())) {
        await txn.delete(table, where: 'id = ?', whereArgs: [id]);
        report.deleted++;
      }
    }
    for (final e in remoteTomb.entries) {
      final slash = e.key.indexOf('/');
      await txn.insert('tombstones',
          {'kind': e.key.substring(0, slash), 'id': e.key.substring(slash + 1), 'deleted_at': e.value},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  });
  return report;
}

Map<String, Object?> _docRow(Map<String, Object?> r, {bool withId = true}) => {
      if (withId) 'id': r['id'],
      'title': r['title'],
      'category': r['category'],
      'content': r['content'],
      'favorite': r['favorite'],
      'status': r['status'],
      'deleted_at': r['deleted_at'],
      'created_at': r['created_at'],
      'updated_at': r['updated_at'],
    };

Future<void> _keepVersion(Transaction txn, Map<String, Object?> doc, int ts) async {
  await txn.insert('document_versions', {
    'id': newId(),
    'document_id': doc['id'],
    'content': doc['content'],
    'created_at': ts,
  });
}

Future<void> _insertConflictCopy(Transaction txn, Map<String, Object?> doc, int ts, String label) async {
  await txn.insert('documents', {
    'id': newId(),
    'title': '${doc['title']} ($label ${_stamp(DateTime.fromMillisecondsSinceEpoch(ts))})',
    'category': doc['category'],
    'content': doc['content'],
    'favorite': 0,
    'status': 'brouillon',
    'deleted_at': null,
    'created_at': ts,
    'updated_at': ts,
  });
}

/// Remplace TOUTES les données locales par celles de [s] (après sauvegarde de sécurité par l'appelant).
Future<void> replaceAllWith(Database db, Snapshot s) async {
  await db.transaction((txn) async {
    for (final t in ['document_versions', 'documents', 'notes', 'assets', 'header_presets', 'user_templates', 'contacts', 'tombstones']) {
      await txn.delete(t);
    }
    for (final r in s.tables['documents']!) {
      await txn.insert('documents', _docRow(r));
    }
    for (final r in s.tables['document_versions']!) {
      await txn.insert('document_versions', {
        'id': r['id'],
        'document_id': r['document_id'],
        'content': r['content'],
        'created_at': r['created_at'],
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (final r in s.tables['notes']!) {
      await txn.insert('notes', Map<String, Object?>.from(r));
    }
    for (final r in s.tables['assets']!) {
      final b = s.assetBytes[r['id']];
      if (b == null) continue;
      await txn.insert('assets', {
        ...r,
        'bytes': b,
        'updated_at': r['updated_at'] ?? r['created_at'],
      });
    }
    for (final t in ['header_presets', 'user_templates', 'contacts', 'tombstones']) {
      for (final r in s.tables[t]!) {
        await txn.insert(t, Map<String, Object?>.from(r));
      }
    }
  });
}
