import 'dart:typed_data';
import '../../sync/tombstones.dart';

import 'package:sqflite/sqflite.dart';

import '../../core/ids.dart';

/// Rubriques de la bibliothèque graphique.
const kAssetKinds = {
  'image': "Bibliothèque d'images",
  'logo': 'Mes logos',
  'background': 'Mes arrière-plans',
};

/// Rubriques créées dans les ateliers (cachets, signatures).
const kStudioKinds = {
  'stamp': 'Mes cachets',
  'signature': 'Mes signatures',
};

class AssetRecord {
  const AssetRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.width,
    required this.height,
    required this.createdAt,
  });

  final String id;
  final String kind;
  final String name;
  final int width;
  final int height;
  final DateTime createdAt;

  double get aspect => height == 0 ? 1 : width / height;

  factory AssetRecord.fromMap(Map<String, Object?> m) => AssetRecord(
        id: m['id'] as String,
        kind: m['kind'] as String,
        name: m['name'] as String,
        width: m['width'] as int,
        height: m['height'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

class HeaderPreset {
  const HeaderPreset(this.id, this.name, this.json);

  final String id;
  final String name;
  final String json;
}

/// Images, logos, arrière-plans (stockés dans la base, donc hors connexion) et en-têtes enregistrés.
class AssetRepository {
  AssetRepository(this._db);

  final Database _db;

  static const _cols = 'id, kind, name, width, height, created_at';

  Future<List<AssetRecord>> list({String? kind}) async {
    final rows = await _db.query('assets',
        columns: _cols.split(', '),
        where: kind == null ? null : 'kind = ?',
        whereArgs: kind == null ? null : [kind],
        orderBy: 'created_at DESC');
    return rows.map(AssetRecord.fromMap).toList();
  }

  Future<AssetRecord?> get(String id) async {
    final rows = await _db.query('assets',
        columns: _cols.split(', '), where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : AssetRecord.fromMap(rows.first);
  }

  Future<Uint8List?> loadBytes(String id) async {
    final rows =
        await _db.query('assets', columns: ['bytes'], where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Uint8List.fromList(rows.first['bytes'] as List<int>);
  }

  Future<AssetRecord> add({
    required String kind,
    required String name,
    required Uint8List bytes,
    required int width,
    required int height,
    String mime = '',
    String? spec,
  }) async {
    final id = newId();
    await _db.insert('assets', {
      'id': id,
      'kind': kind,
      'name': name.trim().isEmpty ? 'Sans nom' : name.trim(),
      'mime': mime,
      'bytes': bytes,
      'width': width,
      'height': height,
      'spec': spec,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    return (await get(id))!;
  }

  Future<String?> loadSpec(String id) async {
    final rows = await _db.query('assets', columns: ['spec'], where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.first['spec'] as String?;
  }

  /// Remplace le dessin d'un cachet/signature (reste modifiable).
  Future<void> updateDesign(String id,
          {required String name, required Uint8List bytes, required int width, required int height, required String spec}) =>
      _db.update(
          'assets',
          {
            'name': name.trim().isEmpty ? 'Sans nom' : name.trim(),
            'bytes': bytes,
            'width': width,
            'height': height,
            'spec': spec,
            'updated_at': DateTime.now().millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [id]);

  Future<void> rename(String id, String name) => _db.update('assets',
      {'name': name.trim().isEmpty ? 'Sans nom' : name.trim(), 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?', whereArgs: [id]);

  Future<void> setKind(String id, String kind) =>
      _db.update('assets', {'kind': kind, 'updated_at': DateTime.now().millisecondsSinceEpoch}, where: 'id = ?', whereArgs: [id]);

  Future<void> delete(String id) => _db.transaction((txn) async {
        await txn.delete('assets', where: 'id = ?', whereArgs: [id]);
        await recordTombstone(txn, 'asset', id);
      });

  // ---- en-têtes enregistrés

  Future<List<HeaderPreset>> headerPresets() async {
    final rows = await _db.query('header_presets', orderBy: 'created_at DESC');
    return [
      for (final r in rows)
        HeaderPreset(r['id'] as String, r['name'] as String, r['json'] as String)
    ];
  }

  Future<void> saveHeaderPreset(String name, String json) async {
    await _db.insert('header_presets', {
      'id': newId(),
      'name': name.trim().isEmpty ? 'Mon en-tête' : name.trim(),
      'json': json,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteHeaderPreset(String id) => _db.transaction((txn) async {
        await txn.delete('header_presets', where: 'id = ?', whereArgs: [id]);
        await recordTombstone(txn, 'header', id);
      });
}
