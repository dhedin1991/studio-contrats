import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/shortcuts.dart';
import '../documents/document_list_page.dart';
import '../security/security_providers.dart';
import 'workspace_controller.dart';
import 'workspace_models.dart';

/// Focus de la barre de recherche globale (Ctrl + F / Ctrl + K).
final searchFocusProvider = Provider<FocusNode>((ref) {
  final f = FocusNode(debugLabel: 'recherche');
  ref.onDispose(f.dispose);
  return f;
});

/// Exécute l'action d'un raccourci global.
void runGlobalAction(String id, WidgetRef ref, GlobalKey<NavigatorState> nav) {
  final ws = ref.read(workspaceProvider.notifier);
  final st = ref.read(settingsProvider.notifier);
  final s = ref.read(settingsProvider);
  switch (id) {
    case 'newDoc':
      final ctx = nav.currentContext;
      if (ctx != null) promptNewDocument(ctx, ref);
    case 'openDocs':
      ws.openSection(Section.documents);
    case 'notes':
      ws.openSection(Section.notes);
    case 'dashboard':
      ws.openSection(Section.dashboard);
    case 'trash':
      ws.openSection(Section.trash);
    case 'settings':
      ws.openSection(Section.settings);
    case 'help':
      ws.openSection(Section.help);
    case 'search' || 'search2':
      ref.read(searchFocusProvider).requestFocus();
    case 'closeTab':
      final t = ref.read(workspaceProvider).activePane.activeTab;
      if (t != null) ws.closeTab(t.id);
    case 'closeAll':
      ws.closeAll();
    case 'nextTab':
      ws.cycleTab(1);
    case 'prevTab':
      ws.cycleTab(-1);
    case 'lock':
      ref.read(lockProvider.notifier).lock();
    case 'toggleNav':
      st.setShowNavigator(!s.showNavigator);
    case 'toggleHistory':
      st.setShowHistory(!s.showHistory);
    case 'toggleView':
      st.setViewMode(s.viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list);
    case 'modeTabs':
      ws.setMode(WindowMode.tabs);
    case 'modeCascade':
      ws.setMode(WindowMode.cascade);
    case 'modeColumns':
      ws.setMode(WindowMode.columns);
    case 'modeTile':
      ws.setMode(WindowMode.tile);
    case 'zoomIn':
      st.zoomIn();
    case 'zoomOut':
      st.zoomOut();
    case 'zoomReset':
      st.resetZoom();
  }
}

Map<ShortcutActivator, VoidCallback> globalBindings(
    WidgetRef ref, GlobalKey<NavigatorState> nav) {
  final map = <ShortcutActivator, VoidCallback>{};
  for (final s in kGlobalShortcuts) {
    map[s.activator] = () => runGlobalAction(s.id, ref, nav);
    for (final a in kShortcutAliases[s.id] ?? const <SingleActivator>[]) {
      map[a] = () => runGlobalAction(s.id, ref, nav);
    }
  }
  return map;
}
