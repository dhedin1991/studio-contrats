-- Studio Contrats : schéma de la base locale SQLite (version 7).
-- Ce script est la référence : l'application crée et met à jour la base automatiquement.
-- Un test automatique vérifie que ce script correspond exactement à la base réelle.

CREATE TABLE documents (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'document',
  content TEXT NOT NULL DEFAULT '{}',          -- document complet (JSON)
  favorite INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'brouillon',
  deleted_at INTEGER,                           -- non nul = dans la corbeille
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX idx_documents_updated ON documents(updated_at);

CREATE TABLE document_versions (               -- historique des versions
  id TEXT PRIMARY KEY,
  document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX idx_versions_doc ON document_versions(document_id, created_at);

CREATE TABLE settings (                         -- réglages de cet appareil (jamais synchronisés)
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE notes (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL DEFAULT '',
  content TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE activity (                         -- journal d'activité
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ts INTEGER NOT NULL,
  kind TEXT NOT NULL,
  label TEXT NOT NULL,
  doc_id TEXT
);
CREATE INDEX idx_activity_ts ON activity(ts);

CREATE TABLE assets (                           -- images, logos, fonds, cachets, signatures
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  name TEXT NOT NULL,
  mime TEXT NOT NULL DEFAULT '',
  bytes BLOB NOT NULL,
  width INTEGER NOT NULL DEFAULT 0,
  height INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  spec TEXT,                                    -- dessin modifiable d'un cachet ou d'une signature (JSON)
  updated_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_assets_kind ON assets(kind, created_at);

CREATE TABLE header_presets (                   -- en-têtes personnels
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  json TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE user_templates (                   -- modèles personnels
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'document',
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE contacts (                         -- clients, partenaires, fournisseurs
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'client',
  json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE tombstones (                       -- suppressions à propager lors de la synchronisation
  id TEXT NOT NULL,
  kind TEXT NOT NULL,
  deleted_at INTEGER NOT NULL,
  PRIMARY KEY (kind, id)
);
