import 'package:sqflite/sqflite.dart';
import '../../sync/tombstones.dart';

import '../../core/ids.dart';

class DocVersion {
  const DocVersion(this.id, this.content, this.createdAt);
  final String id;
  final String content;
  final DateTime createdAt;
}

const docCategories = <String, String>{
  'contrat': 'Contrat',
  'convention': 'Convention',
  'accord': 'Accord',
  'courrier': 'Courrier',
  'administratif': 'Document administratif',
  'facture': 'Facture',
  'virement': 'Ordre de virement',
  'document': 'Document libre',
};

/// Catégories comptées comme « contrats » dans le tableau de bord.
const contractCategories = ['contrat', 'convention', 'accord'];

const kStatusDraft = 'brouillon';
const kStatusDone = 'finalise';

const docStatuses = <String, String>{
  kStatusDraft: 'Brouillon',
  kStatusDone: 'Finalisé',
};

class DocumentRecord {
  const DocumentRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.favorite,
    required this.status,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String category;
  final bool favorite;
  final String status;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get categoryLabel => docCategories[category] ?? category;
  String get statusLabel => docStatuses[status] ?? status;
  bool get isFinal => status == kStatusDone;
  bool get inTrash => deletedAt != null;

  factory DocumentRecord.fromMap(Map<String, Object?> m) => DocumentRecord(
        id: m['id'] as String,
        title: m['title'] as String,
        category: m['category'] as String,
        favorite: (m['favorite'] as int) == 1,
        status: (m['status'] as String?) ?? kStatusDraft,
        deletedAt: m['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['deleted_at'] as int),
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
      );
}

class ActivityEntry {
  const ActivityEntry({
    required this.ts,
    required this.kind,
    required this.label,
    this.docId,
  });

  final DateTime ts;
  final String kind;
  final String label;
  final String? docId;
}

/// Chiffres du tableau de bord, calculés à partir des vrais documents.
class DocStats {
  const DocStats({
    required this.total,
    required this.finalised,
    required this.favorites,
    required this.active7,
    required this.contracts,
    required this.activityPerDay,
  });

  final int total;
  final int finalised;
  final int favorites;

  /// Documents modifiés au cours des 7 derniers jours.
  final int active7;
  final int contracts;

  /// Nombre d'événements par jour, du plus ancien (J-6) à aujourd'hui.
  final List<int> activityPerDay;

  double ratio(int n) => total == 0 ? 0 : n / total;
}

class DocumentRepository {
  DocumentRepository(this._db);

  final Database _db;

  static const _cols =
      'id, title, category, favorite, status, deleted_at, created_at, updated_at';

  Future<void> _log(DatabaseExecutor e, String kind, String label, String? docId) async {
    await e.insert('activity', {
      'ts': DateTime.now().millisecondsSinceEpoch,
      'kind': kind,
      'label': label,
      'doc_id': docId,
    });
  }

  Future<DocumentRecord> create({
    required String title,
    String category = 'document',
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = newId();
    final name = title.trim().isEmpty ? 'Sans titre' : title.trim();
    await _db.transaction((txn) async {
      await txn.insert('documents', {
        'id': id,
        'title': name,
        'category': category,
        'content': '{}',
        'favorite': 0,
        'status': kStatusDraft,
        'created_at': now,
        'updated_at': now,
      });
      await _log(txn, 'created', '$name — créé', id);
    });
    return (await get(id))!;
  }

  Future<DocumentRecord?> get(String id) async {
    final rows = await _db.query('documents',
        columns: _cols.split(', '), where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : DocumentRecord.fromMap(rows.first);
  }

  Future<List<DocumentRecord>> list({
    String query = '',
    bool favoritesOnly = false,
    List<String> categories = const [],
    String? status,
    bool trash = false,
    int? limit,
  }) async {
    final where = <String>[trash ? 'deleted_at IS NOT NULL' : 'deleted_at IS NULL'];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      where.add('title LIKE ?');
      args.add('%${query.trim()}%');
    }
    if (favoritesOnly) where.add('favorite = 1');
    if (status != null) {
      where.add('status = ?');
      args.add(status);
    }
    if (categories.isNotEmpty) {
      where.add('category IN (${List.filled(categories.length, '?').join(',')})');
      args.addAll(categories);
    }
    final rows = await _db.query(
      'documents',
      columns: _cols.split(', '),
      where: where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: trash ? 'deleted_at DESC' : 'updated_at DESC',
      limit: limit,
    );
    return rows.map(DocumentRecord.fromMap).toList();
  }

  Future<String?> loadContent(String id) async {
    final rows = await _db.query('documents',
        columns: ['content'], where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.first['content'] as String;
  }

  /// Enregistre le contenu. Avec [snapshot], une version est ajoutée à l'historique.
  Future<void> saveContent(String id, String content, {bool snapshot = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      await txn.update('documents', {'content': content, 'updated_at': now},
          where: 'id = ?', whereArgs: [id]);
      if (snapshot) {
        await txn.insert('document_versions', {
          'id': newId(),
          'document_id': id,
          'content': content,
          'created_at': now,
        });
        final t = await txn.query('documents',
            columns: ['title'], where: 'id = ?', whereArgs: [id]);
        final title = t.isEmpty ? 'Document' : t.first['title'] as String;
        await _log(txn, 'edited', '$title — modifié', id);
      }
    });
  }

  /// Historique d'un document, du plus récent au plus ancien.
  Future<List<DocVersion>> versions(String id) async {
    final rows = await _db.query('document_versions',
        where: 'document_id = ?', whereArgs: [id], orderBy: 'created_at DESC, rowid DESC');
    return [
      for (final r in rows)
        DocVersion(r['id'] as String, r['content'] as String,
            DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int))
    ];
  }

  /// Revient à une version précédente. L'état actuel est d'abord gardé dans l'historique.
  Future<String?> restoreVersion(String docId, String versionId) async {
    return _db.transaction((txn) async {
      final v = await txn.query('document_versions', where: 'id = ? AND document_id = ?', whereArgs: [versionId, docId]);
      final cur = await txn.query('documents', columns: ['content', 'title'], where: 'id = ?', whereArgs: [docId]);
      if (v.isEmpty || cur.isEmpty) return null;
      final now = DateTime.now().millisecondsSinceEpoch;
      await txn.insert('document_versions', {
        'id': newId(),
        'document_id': docId,
        'content': cur.first['content'],
        'created_at': now,
      });
      final content = v.first['content'] as String;
      await txn.update('documents', {'content': content, 'updated_at': now + 1},
          where: 'id = ?', whereArgs: [docId]);
      await _log(txn, 'edited', '${cur.first['title']} — version restaurée', docId);
      return content;
    });
  }

  Future<int> versionCount(String id) async {
    final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS n FROM document_versions WHERE document_id = ?', [id]);
    return (rows.first['n'] as int?) ?? 0;
  }

  Future<void> rename(String id, String title) async {
    final name = title.trim().isEmpty ? 'Sans titre' : title.trim();
    await _db.transaction((txn) async {
      await txn.update(
        'documents',
        {'title': name, 'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _log(txn, 'renamed', 'Renommé en « $name »', id);
    });
  }

  Future<void> setFavorite(String id, bool value) async {
    await _db.update('documents',
        {'favorite': value ? 1 : 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setStatus(String id, String status) async {
    await _db.transaction((txn) async {
      await txn.update('documents', {'status': status, 'updated_at': DateTime.now().millisecondsSinceEpoch},
          where: 'id = ?', whereArgs: [id]);
      final t = await txn.query('documents',
          columns: ['title'], where: 'id = ?', whereArgs: [id]);
      final title = t.isEmpty ? 'Document' : t.first['title'] as String;
      await _log(txn, 'status', '$title — ${(docStatuses[status] ?? status).toLowerCase()}', id);
    });
  }

  /// Met le document à la corbeille (récupérable).
  Future<void> delete(String id) async {
    await _db.transaction((txn) async {
      final t = await txn.query('documents',
          columns: ['title'], where: 'id = ?', whereArgs: [id]);
      if (t.isEmpty) return;
      await txn.update('documents', {'deleted_at': DateTime.now().millisecondsSinceEpoch, 'updated_at': DateTime.now().millisecondsSinceEpoch},
          where: 'id = ?', whereArgs: [id]);
      await _log(txn, 'deleted', '${t.first['title']} — mis à la corbeille', id);
    });
  }

  Future<void> restore(String id) async {
    await _db.transaction((txn) async {
      final t = await txn.query('documents',
          columns: ['title'], where: 'id = ?', whereArgs: [id]);
      if (t.isEmpty) return;
      await txn.update('documents', {'deleted_at': null, 'updated_at': DateTime.now().millisecondsSinceEpoch},
          where: 'id = ?', whereArgs: [id]);
      await _log(txn, 'restored', '${t.first['title']} — restauré', id);
    });
  }

  /// Suppression définitive (depuis la corbeille).
  Future<void> purge(String id) async {
    await _db.transaction((txn) async {
      final t = await txn.query('documents',
          columns: ['title'], where: 'id = ?', whereArgs: [id]);
      if (t.isEmpty) return;
      await txn.delete('documents', where: 'id = ?', whereArgs: [id]);
      await recordTombstone(txn, 'document', id);
      await _log(txn, 'deleted', '${t.first['title']} — supprimé définitivement', null);
    });
  }

  Future<int> emptyTrash() async {
    return _db.transaction((txn) async {
      final ids = await txn.query('documents', columns: ['id'], where: 'deleted_at IS NOT NULL');
      for (final r in ids) {
        await recordTombstone(txn, 'document', r['id'] as String);
      }
      final n = await txn.delete('documents', where: 'deleted_at IS NOT NULL');
      if (n > 0) await _log(txn, 'deleted', 'Corbeille vidée ($n document${n > 1 ? 's' : ''})', null);
      return n;
    });
  }

  Future<int> trashCount() async {
    final r = await _db.rawQuery('SELECT COUNT(*) AS n FROM documents WHERE deleted_at IS NOT NULL');
    return r.first['n'] as int;
  }

  Future<List<ActivityEntry>> recentActivity({int limit = 50}) async {
    final rows = await _db.query('activity', orderBy: 'ts DESC, id DESC', limit: limit);
    return [
      for (final r in rows)
        ActivityEntry(
          ts: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
          kind: r['kind'] as String,
          label: r['label'] as String,
          docId: r['doc_id'] as String?,
        )
    ];
  }

  Future<DocStats> stats({DateTime? now}) async {
    final today = now ?? DateTime.now();
    final startToday = DateTime(today.year, today.month, today.day);
    final since7 = today.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final marks = List.filled(contractCategories.length, '?').join(',');
    final r = (await _db.rawQuery('''
      SELECT COUNT(*) AS total,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0) AS fin,
        COALESCE(SUM(CASE WHEN favorite = 1 THEN 1 ELSE 0 END), 0) AS fav,
        COALESCE(SUM(CASE WHEN updated_at >= ? THEN 1 ELSE 0 END), 0) AS act,
        COALESCE(SUM(CASE WHEN category IN ($marks) THEN 1 ELSE 0 END), 0) AS con
      FROM documents WHERE deleted_at IS NULL''', [kStatusDone, since7, ...contractCategories])).first;

    final from = startToday.subtract(const Duration(days: 6));
    final events = await _db.query('activity',
        columns: ['ts'],
        where: 'ts >= ?',
        whereArgs: [from.millisecondsSinceEpoch]);
    final perDay = List.filled(7, 0);
    for (final e in events) {
      final d = DateTime.fromMillisecondsSinceEpoch(e['ts'] as int);
      final day = DateTime(d.year, d.month, d.day);
      final i = day.difference(from).inDays;
      if (i >= 0 && i < 7) perDay[i]++;
    }
    return DocStats(
      total: r['total'] as int,
      finalised: r['fin'] as int,
      favorites: r['fav'] as int,
      active7: r['act'] as int,
      contracts: r['con'] as int,
      activityPerDay: perDay,
    );
  }
}
