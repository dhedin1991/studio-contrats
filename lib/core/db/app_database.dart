import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Base de données locale (SQLite). Fonctionne hors connexion.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const schemaVersion = 8;

  /// Ouvre la base. [factory] et [path] servent aux tests (base en mémoire).
  static Future<AppDatabase> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ??
        p.join((await getApplicationSupportDirectory()).path, 'studio_contrats.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onCreate(Database d, int version) async {
    await d.execute('''
      CREATE TABLE documents (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'document',
        content TEXT NOT NULL DEFAULT '{}',
        favorite INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'brouillon',
        deleted_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await d.execute('CREATE INDEX idx_documents_updated ON documents(updated_at)');
    await d.execute('''
      CREATE TABLE document_versions (
        id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )''');
    await d.execute(
        'CREATE INDEX idx_versions_doc ON document_versions(document_id, created_at)');
    await d.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');
    await _createV2Tables(d);
    await _createV3Tables(d);
    await _addV5(d);
    await _createV6(d);
    await _createV7(d);
    await _createV8(d);
  }

  /// Images importées et en-têtes personnels (ajoutés en version 3).
  static Future<void> _createV3Tables(Database d) async {
    await d.execute('''
      CREATE TABLE assets (
        id TEXT PRIMARY KEY,
        kind TEXT NOT NULL,
        name TEXT NOT NULL,
        mime TEXT NOT NULL DEFAULT '',
        bytes BLOB NOT NULL,
        width INTEGER NOT NULL DEFAULT 0,
        height INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )''');
    await d.execute('CREATE INDEX idx_assets_kind ON assets(kind, created_at)');
    await d.execute('''
      CREATE TABLE header_presets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        json TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )''');
  }

  /// Bloc-notes et journal d'activité (ajoutés en version 2).
  static Future<void> _createV2Tables(Database d) async {
    await d.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await d.execute('''
      CREATE TABLE activity (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ts INTEGER NOT NULL,
        kind TEXT NOT NULL,
        label TEXT NOT NULL,
        doc_id TEXT
      )''');
    await d.execute('CREATE INDEX idx_activity_ts ON activity(ts)');
  }

  // Les migrations s'ajoutent ici (toujours en plus de _onCreate).
  /// Cachets et signatures : le dessin (JSON) est conservé pour rester modifiable.
  static Future<void> _addV5(Database d) =>
      d.execute('ALTER TABLE assets ADD COLUMN spec TEXT');

  /// Modèles personnels de l'utilisateur (contenu complet d'un document).
  static Future<void> _createV6(Database d) => d.execute('''
      CREATE TABLE user_templates (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'document',
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )''');

  /// Synchronisation : date de modification des images + suppressions à propager.
  static Future<void> _createV7(Database d) async {
    await d.execute('ALTER TABLE assets ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0');
    await d.execute('UPDATE assets SET updated_at = created_at');
    await d.execute('''
      CREATE TABLE tombstones (
        id TEXT NOT NULL,
        kind TEXT NOT NULL,
        deleted_at INTEGER NOT NULL,
        PRIMARY KEY (kind, id)
      )''');
  }

  /// Clients, partenaires et fournisseurs.
  static Future<void> _createV8(Database d) => d.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'client',
        json TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');

  static Future<void> _onUpgrade(Database d, int from, int to) async {
    if (from < 2) {
      await d.execute(
          "ALTER TABLE documents ADD COLUMN status TEXT NOT NULL DEFAULT 'brouillon'");
      await _createV2Tables(d);
    }
    if (from < 3) {
      await _createV3Tables(d);
    }
    if (from < 4) {
      await d.execute('ALTER TABLE documents ADD COLUMN deleted_at INTEGER');
    }
    if (from < 5) {
      await _addV5(d);
    }
    if (from < 6) {
      await _createV6(d);
    }
    if (from < 7) {
      await _createV7(d);
    }
    if (from < 8) {
      await _createV8(d);
    }
  }

  Future<String?> getSetting(String key) async {
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> close() => db.close();
}
