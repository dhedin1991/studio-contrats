import 'package:sqflite/sqflite.dart';

import '../../core/ids.dart';

const docCategories = <String, String>{
  'contrat': 'Contrat',
  'convention': 'Convention',
  'accord': 'Accord',
  'courrier': 'Courrier',
  'administratif': 'Document administratif',
  'document': 'Document libre',
};

class DocumentRecord {
  const DocumentRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.favorite,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String category;
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get categoryLabel => docCategories[category] ?? category;

  factory DocumentRecord.fromMap(Map<String, Object?> m) => DocumentRecord(
        id: m['id'] as String,
        title: m['title'] as String,
        category: m['category'] as String,
        favorite: (m['favorite'] as int) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
      );
}

class DocumentRepository {
  DocumentRepository(this._db);

  final Database _db;

  static const _cols = 'id, title, category, favorite, created_at, updated_at';

  Future<DocumentRecord> create({
    required String title,
    String category = 'document',
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = newId();
    await _db.insert('documents', {
      'id': id,
      'title': title.trim().isEmpty ? 'Sans titre' : title.trim(),
      'category': category,
      'content': '{}',
      'favorite': 0,
      'created_at': now,
      'updated_at': now,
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
    int? limit,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      where.add('title LIKE ?');
      args.add('%${query.trim()}%');
    }
    if (favoritesOnly) where.add('favorite = 1');
    if (categories.isNotEmpty) {
      where.add('category IN (${List.filled(categories.length, '?').join(',')})');
      args.addAll(categories);
    }
    final rows = await _db.query(
      'documents',
      columns: _cols.split(', '),
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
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
      }
    });
  }

  Future<int> versionCount(String id) async {
    final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS n FROM document_versions WHERE document_id = ?', [id]);
    return (rows.first['n'] as int?) ?? 0;
  }

  Future<void> rename(String id, String title) async {
    await _db.update(
      'documents',
      {
        'title': title.trim().isEmpty ? 'Sans titre' : title.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> setFavorite(String id, bool value) async {
    await _db.update('documents', {'favorite': value ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(String id) async {
    await _db.delete('documents', where: 'id = ?', whereArgs: [id]);
  }
}
