import 'package:sqflite/sqflite.dart';
import '../../sync/tombstones.dart';

import '../../core/ids.dart';

class UserTemplate {
  const UserTemplate(this.id, this.name, this.category, this.content, this.createdAt);

  final String id;
  final String name;
  final String category;
  final String content;
  final DateTime createdAt;
}

/// Modèles personnels : copie complète d'un document (texte, en-tête, pied de page, éléments, champs).
class TemplateRepository {
  TemplateRepository(this._db);
  final Database _db;

  Future<UserTemplate> add({required String name, required String category, required String content}) async {
    final id = newId();
    final now = DateTime.now();
    final n = name.trim().isEmpty ? 'Mon modèle' : name.trim();
    await _db.insert('user_templates', {
      'id': id,
      'name': n,
      'category': category,
      'content': content,
      'created_at': now.millisecondsSinceEpoch,
    });
    return UserTemplate(id, n, category, content, now);
  }

  Future<List<UserTemplate>> list() async {
    final rows = await _db.query('user_templates', orderBy: 'created_at DESC');
    return [
      for (final r in rows)
        UserTemplate(r['id'] as String, r['name'] as String, r['category'] as String, r['content'] as String,
            DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int))
    ];
  }

  Future<void> rename(String id, String name) =>
      _db.update('user_templates', {'name': name.trim().isEmpty ? 'Mon modèle' : name.trim()},
          where: 'id = ?', whereArgs: [id]);

  Future<void> delete(String id) => _db.transaction((txn) async {
        await txn.delete('user_templates', where: 'id = ?', whereArgs: [id]);
        await recordTombstone(txn, 'template', id);
      });
}
