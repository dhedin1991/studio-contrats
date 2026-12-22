import 'package:flutter/material.dart';

enum Section {
  dashboard,
  contracts,
  documents,
  templates,
  images,
  logos,
  stamps,
  signatures,
  headers,
  backgrounds,
  favorites,
  drafts,
  trash,
  billing,
  contacts,
  register,
  notes,
  backup,
  settings,
  help,
  editor,
}

extension SectionInfo on Section {
  bool get inNav => this != Section.editor;

  String get label => switch (this) {
        Section.dashboard => 'Tableau de bord',
        Section.contracts => 'Mes contrats',
        Section.documents => 'Mes documents',
        Section.templates => 'Mes modèles',
        Section.images => "Bibliothèque d'images",
        Section.logos => 'Mes logos',
        Section.stamps => 'Atelier de cachets',
        Section.signatures => 'Atelier de signatures',
        Section.headers => 'Mes en-têtes',
        Section.backgrounds => 'Mes arrière-plans',
        Section.favorites => 'Favoris',
        Section.drafts => 'Brouillons',
        Section.trash => 'Corbeille',
        Section.billing => 'Factures et virements',
        Section.contacts => 'Clients et partenaires',
        Section.register => 'Registre des contrats',
        Section.notes => 'Bloc-notes',
        Section.backup => 'Sauvegarde et synchronisation',
        Section.settings => 'Paramètres',
        Section.help => "Mode d'emploi",
        Section.editor => 'Éditeur',
      };

  IconData get icon => switch (this) {
        Section.dashboard => Icons.space_dashboard_outlined,
        Section.contracts => Icons.gavel_outlined,
        Section.documents => Icons.description_outlined,
        Section.templates => Icons.dashboard_customize_outlined,
        Section.images => Icons.photo_library_outlined,
        Section.logos => Icons.workspace_premium_outlined,
        Section.stamps => Icons.approval_outlined,
        Section.signatures => Icons.draw_outlined,
        Section.headers => Icons.vertical_align_top,
        Section.backgrounds => Icons.wallpaper_outlined,
        Section.favorites => Icons.star_outline,
        Section.drafts => Icons.edit_note,
        Section.trash => Icons.delete_outline,
        Section.billing => Icons.receipt_long_outlined,
        Section.contacts => Icons.contacts_outlined,
        Section.register => Icons.fact_check_outlined,
        Section.notes => Icons.sticky_note_2_outlined,
        Section.backup => Icons.cloud_sync_outlined,
        Section.settings => Icons.settings_outlined,
        Section.help => Icons.menu_book_outlined,
        Section.editor => Icons.edit_document,
      };

  /// Phase du plan de développement où le module devient disponible.
  String get phase => switch (this) {
        Section.images ||
        Section.logos ||
        Section.headers ||
        Section.backgrounds =>
          'Phase 3 — Personnalisation graphique',
        Section.stamps || Section.signatures => 'Phase 4 — Ateliers spécialisés',
        Section.templates => 'Phase 5 — Modèles et automatisation',
        _ => '',
      };
}

/// Disposition des fenêtres : onglets, cascade (fenêtres flottantes), colonnes ou mosaïque.
enum WindowMode { tabs, cascade, columns, tile }

extension WindowModeInfo on WindowMode {
  String get label => switch (this) {
        WindowMode.tabs => 'Onglets',
        WindowMode.cascade => 'Cascade',
        WindowMode.columns => 'Colonnes',
        WindowMode.tile => 'Mosaïque',
      };

  IconData get icon => switch (this) {
        WindowMode.tabs => Icons.tab,
        WindowMode.cascade => Icons.filter_none,
        WindowMode.columns => Icons.view_column_outlined,
        WindowMode.tile => Icons.grid_view,
      };
}

WindowMode parseWindowMode(String? s) => s == 'floating'
    ? WindowMode.cascade
    : WindowMode.values.firstWhere((m) => m.name == s, orElse: () => WindowMode.tabs);

class WorkTab {
  const WorkTab({
    required this.id,
    required this.section,
    required this.title,
    this.docId,
  });

  final String id;
  final Section section;
  final String title;
  final String? docId;
}

const _keep = Object();

class Pane {
  const Pane({required this.id, required this.tabs, this.activeTabId});

  final String id;
  final List<WorkTab> tabs;
  final String? activeTabId;

  WorkTab? get activeTab {
    for (final t in tabs) {
      if (t.id == activeTabId) return t;
    }
    return tabs.isEmpty ? null : tabs.first;
  }

  Pane copyWith({List<WorkTab>? tabs, Object? activeTabId = _keep}) => Pane(
        id: id,
        tabs: tabs ?? this.tabs,
        activeTabId:
            identical(activeTabId, _keep) ? this.activeTabId : activeTabId as String?,
      );
}

class FloatWin {
  const FloatWin({
    required this.tab,
    required this.pos,
    this.size = const Size(560, 400),
  });

  final WorkTab tab;
  final Offset pos;
  final Size size;

  FloatWin copyWith({Offset? pos, Size? size}) =>
      FloatWin(tab: tab, pos: pos ?? this.pos, size: size ?? this.size);
}

class WorkspaceState {
  const WorkspaceState({
    required this.panes,
    required this.activePaneId,
    required this.floats,
  });

  final List<Pane> panes;
  final String activePaneId;
  final List<FloatWin> floats;

  Pane get activePane =>
      panes.firstWhere((p) => p.id == activePaneId, orElse: () => panes.first);

  WorkspaceState copyWith({
    List<Pane>? panes,
    String? activePaneId,
    List<FloatWin>? floats,
  }) =>
      WorkspaceState(
        panes: panes ?? this.panes,
        activePaneId: activePaneId ?? this.activePaneId,
        floats: floats ?? this.floats,
      );
}
