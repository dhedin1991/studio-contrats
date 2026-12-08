import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'workspace_models.dart';

/// Nombre maximum de colonnes côte à côte.
const kMaxColumns = 4;

/// Nombre maximum de fenêtres en mosaïque.
const kMaxTiles = 6;

final workspaceProvider =
    NotifierProvider<WorkspaceController, WorkspaceState>(WorkspaceController.new);

/// Gère les onglets (comme un navigateur), les colonnes et les fenêtres flottantes.
class WorkspaceController extends Notifier<WorkspaceState> {
  int _n = 0;
  String _id(String prefix) => '$prefix${_n++}';

  @override
  WorkspaceState build() {
    final tab = WorkTab(
        id: _id('t'), section: Section.dashboard, title: Section.dashboard.label);
    final pane = Pane(id: _id('p'), tabs: [tab], activeTabId: tab.id);
    return WorkspaceState(panes: [pane], activePaneId: pane.id, floats: const []);
  }

  /// Ouvre une section (ou un document) : active l'onglet existant sinon en crée un.
  void openSection(Section section, {String? docId, String? title}) {
    final s = state;
    for (final p in s.panes) {
      for (final t in p.tabs) {
        if (t.section == section && t.docId == docId) {
          state = s.copyWith(
            activePaneId: p.id,
            panes: [
              for (final q in s.panes)
                q.id == p.id ? q.copyWith(activeTabId: t.id) : q
            ],
          );
          return;
        }
      }
    }
    for (final f in s.floats) {
      if (f.tab.section == section && f.tab.docId == docId) {
        bringToFront(f.tab.id);
        return;
      }
    }
    final tab = WorkTab(
        id: _id('t'), section: section, title: title ?? section.label, docId: docId);
    _place(tab);
  }

  /// Place un nouvel onglet selon la disposition choisie.
  void _place(WorkTab tab) {
    final s = state;
    if (s.activePane.tabs.isEmpty) {
      _addToPane(s.activePane.id, tab, s);
      return;
    }
    final mode = ref.read(settingsProvider).windowMode;
    switch (mode) {
      case WindowMode.tabs:
        _addToPane(s.activePane.id, tab, s);
      case WindowMode.columns || WindowMode.tile:
        final max = mode == WindowMode.columns ? kMaxColumns : kMaxTiles;
        if (s.panes.length < max) {
          final np = Pane(id: _id('p'), tabs: [tab], activeTabId: tab.id);
          final i = s.panes.indexWhere((p) => p.id == s.activePaneId);
          final panes = [...s.panes]..insert(i < 0 ? s.panes.length : i + 1, np);
          state = s.copyWith(panes: panes, activePaneId: np.id);
        } else {
          _addToPane(s.activePane.id, tab, s);
        }
      case WindowMode.cascade:
        state = s.copyWith(
            floats: [...s.floats, FloatWin(tab: tab, pos: _cascadePos(s.floats.length))]);
    }
  }

  Offset _cascadePos(int i) => Offset(24.0 + 28.0 * (i % 8), 24.0 + 28.0 * (i % 8));

  /// Change la disposition et réorganise les fenêtres ouvertes.
  void setMode(WindowMode mode) {
    ref.read(settingsProvider.notifier).setWindowMode(mode);
    final s = state;
    final tabs = <WorkTab>[
      for (final p in s.panes) ...p.tabs,
      for (final f in s.floats) f.tab,
    ];
    if (tabs.isEmpty) return;
    final activeId = s.activePane.activeTab?.id ?? tabs.first.id;
    if (mode == WindowMode.tabs) {
      final pane = Pane(id: _id('p'), tabs: tabs, activeTabId: activeId);
      state = WorkspaceState(panes: [pane], activePaneId: pane.id, floats: const []);
      return;
    }
    if (mode == WindowMode.cascade) {
      final pane = Pane(id: _id('p'), tabs: const []);
      state = WorkspaceState(panes: [pane], activePaneId: pane.id, floats: [
        for (var i = 0; i < tabs.length; i++) FloatWin(tab: tabs[i], pos: _cascadePos(i)),
      ]);
      return;
    }
    final cap = mode == WindowMode.columns ? kMaxColumns : kMaxTiles;
    final n = tabs.length < cap ? tabs.length : cap;
    final panes = <Pane>[];
    for (var i = 0; i < n; i++) {
      final group = i == n - 1 ? tabs.sublist(i) : [tabs[i]];
      final active = group.any((t) => t.id == activeId) ? activeId : group.first.id;
      panes.add(Pane(id: _id('p'), tabs: group, activeTabId: active));
    }
    final activePane = panes.firstWhere((p) => p.tabs.any((t) => t.id == activeId),
        orElse: () => panes.first);
    state = WorkspaceState(panes: panes, activePaneId: activePane.id, floats: const []);
  }

  /// Ferme tous les onglets et toutes les fenêtres.
  void closeAll() {
    final pane = Pane(id: _id('p'), tabs: const []);
    state = WorkspaceState(panes: [pane], activePaneId: pane.id, floats: const []);
  }

  /// Remet toutes les fenêtres flottantes dans la colonne active.
  void dockAllFloats() {
    for (final f in [...state.floats]) {
      dockFloat(f.tab.id);
    }
  }

  void closeAllFloats() {
    state = state.copyWith(floats: const []);
  }

  void _addToPane(String paneId, WorkTab tab, WorkspaceState s) {
    state = s.copyWith(
      activePaneId: paneId,
      panes: [
        for (final p in s.panes)
          p.id == paneId
              ? p.copyWith(tabs: [...p.tabs, tab], activeTabId: tab.id)
              : p
      ],
    );
  }

  /// Passe à l'onglet suivant (+1) ou précédent (−1) de la colonne active.
  void cycleTab(int delta) {
    final p = state.activePane;
    if (p.tabs.length < 2) return;
    final i = p.tabs.indexWhere((t) => t.id == p.activeTab?.id);
    final n = (i + delta) % p.tabs.length;
    activateTab(p.id, p.tabs[n < 0 ? n + p.tabs.length : n].id);
  }

  void setActivePane(String paneId) {
    if (state.activePaneId != paneId && state.panes.any((p) => p.id == paneId)) {
      state = state.copyWith(activePaneId: paneId);
    }
  }

  void activateTab(String paneId, String tabId) {
    state = state.copyWith(
      activePaneId: paneId,
      panes: [
        for (final p in state.panes)
          p.id == paneId ? p.copyWith(activeTabId: tabId) : p
      ],
    );
  }

  void closeTab(String tabId) {
    final (s, _) = _extract(state, tabId);
    state = s;
  }

  /// Déplace un onglet vers une autre colonne.
  void moveTab(String tabId, String toPaneId) {
    final source = _paneOf(tabId);
    if (source == toPaneId) return;
    final (s, tab) = _extract(state, tabId);
    if (tab == null || !s.panes.any((p) => p.id == toPaneId)) {
      return;
    }
    _addToPane(toPaneId, tab, s);
  }

  /// Place l'onglet dans une nouvelle colonne à droite de sa colonne actuelle.
  void splitToColumn(String tabId) {
    final sourceId = _paneOf(tabId);
    if (sourceId != null) {
      final src = state.panes.firstWhere((p) => p.id == sourceId);
      if (src.tabs.length < 2) return; // déjà seul dans sa colonne
    }
    final (s, tab) = _extract(state, tabId);
    if (tab == null) return;
    final newPane = Pane(id: _id('p'), tabs: [tab], activeTabId: tab.id);
    var index = s.panes.length;
    if (sourceId != null) {
      final i = s.panes.indexWhere((p) => p.id == sourceId);
      if (i >= 0) index = i + 1;
    }
    final panes = [...s.panes]..insert(index, newPane);
    state = s.copyWith(panes: panes, activePaneId: newPane.id);
  }

  /// Détache l'onglet dans une fenêtre flottante (déplaçable, redimensionnable).
  void floatTab(String tabId) {
    final (s, tab) = _extract(state, tabId);
    if (tab == null) return;
    state = s.copyWith(
        floats: [...s.floats, FloatWin(tab: tab, pos: _cascadePos(s.floats.length))]);
  }

  /// Remet une fenêtre flottante dans la colonne active.
  void dockFloat(String tabId) {
    final (s, tab) = _extract(state, tabId);
    if (tab == null) return;
    _addToPane(s.activePane.id, tab, s);
  }

  void moveFloat(String tabId, Offset delta) => _updateFloat(
      tabId, (f) => f.copyWith(pos: f.pos + delta));

  void resizeFloat(String tabId, Offset delta) => _updateFloat(tabId, (f) {
        final w = (f.size.width + delta.dx).clamp(280.0, 2000.0);
        final h = (f.size.height + delta.dy).clamp(180.0, 2000.0);
        return f.copyWith(size: Size(w, h));
      });

  void bringToFront(String tabId) {
    final i = state.floats.indexWhere((f) => f.tab.id == tabId);
    if (i < 0 || i == state.floats.length - 1) return;
    final list = [...state.floats];
    final f = list.removeAt(i);
    state = state.copyWith(floats: [...list, f]);
  }

  void _updateFloat(String tabId, FloatWin Function(FloatWin) fn) {
    state = state.copyWith(floats: [
      for (final f in state.floats) f.tab.id == tabId ? fn(f) : f
    ]);
  }

  String? _paneOf(String tabId) {
    for (final p in state.panes) {
      if (p.tabs.any((t) => t.id == tabId)) return p.id;
    }
    return null;
  }

  /// Retire un onglet (colonne ou flottant) et nettoie les colonnes vides.
  (WorkspaceState, WorkTab?) _extract(WorkspaceState s, String tabId) {
    WorkTab? found;
    final panes = <Pane>[];
    for (final p in s.panes) {
      final i = p.tabs.indexWhere((t) => t.id == tabId);
      if (i < 0) {
        panes.add(p);
        continue;
      }
      found = p.tabs[i];
      final tabs = [...p.tabs]..removeAt(i);
      String? active = p.activeTabId;
      if (active == tabId) {
        active = tabs.isEmpty ? null : tabs[i.clamp(0, tabs.length - 1)].id;
      }
      panes.add(p.copyWith(tabs: tabs, activeTabId: active));
    }
    final floats = <FloatWin>[];
    for (final f in s.floats) {
      if (f.tab.id == tabId) {
        found = f.tab;
      } else {
        floats.add(f);
      }
    }
    var kept = panes;
    if (panes.length > 1) {
      kept = panes.where((p) => p.tabs.isNotEmpty).toList();
      if (kept.isEmpty) kept = [panes.first];
    }
    final activeId = kept.any((p) => p.id == s.activePaneId)
        ? s.activePaneId
        : kept.first.id;
    return (s.copyWith(panes: kept, floats: floats, activePaneId: activeId), found);
  }
}
