import 'package:sqflite/sqflite.dart';
import '../../sync/tombstones.dart';

import '../../core/ids.dart';

class Note {
  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String content;
  final DateTime updatedAt;

  /// Titre affiché : le titre saisi, sinon la première ligne du texte.
  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    final first = content.trim().split('\n').first.trim();
    return first.isEmpty ? 'Note vide' : first;
  }

  factory Note.fromMap(Map<String, Object?> m) => Note(
        id: m['id'] as String,
        title: m['title'] as String,
        content: m['content'] as String,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
      );
}

/// Bloc-notes intégré : plusieurs notes, enregistrées localement.
class NotesRepository {
  NotesRepository(this._db);

  final Database _db;

  Future<List<Note>> list() async {
    final rows = await _db.query('notes', orderBy: 'updated_at DESC');
    return rows.map(Note.fromMap).toList();
  }

  Future<Note?> get(String id) async {
    final rows = await _db.query('notes', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Note.fromMap(rows.first);
  }

  Future<Note> create() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = newId();
    await _db.insert('notes', {
      'id': id,
      'title': '',
      'content': '',
      'created_at': now,
      'updated_at': now,
    });
    return (await get(id))!;
  }

  Future<void> update(String id, {required String title, required String content}) async {
    await _db.update(
      'notes',
      {'title': title, 'content': content, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(String id) async {
    await _db.transaction((txn) async {
      await txn.delete('notes', where: 'id = ?', whereArgs: [id]);
      await recordTombstone(txn, 'note', id);
    });
  }
}
