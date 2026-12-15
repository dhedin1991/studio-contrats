import 'package:sqflite/sqflite.dart';

/// Mémorise une suppression pour qu'elle soit propagée aux autres appareils.
Future<void> recordTombstone(DatabaseExecutor e, String kind, String id) => e.insert(
    'tombstones', {'kind': kind, 'id': id, 'deleted_at': DateTime.now().millisecondsSinceEpoch},
    conflictAlgorithm: ConflictAlgorithm.replace);
