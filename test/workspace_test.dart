import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/features/workspace/workspace_controller.dart';
import 'package:studio_contrats/features/workspace/workspace_models.dart';

void main() {
  late ProviderContainer c;
  WorkspaceController ctl() => c.read(workspaceProvider.notifier);
  WorkspaceState st() => c.read(workspaceProvider);

  setUp(() => c = ProviderContainer());

  tearDown(() => c.dispose());

  test('démarre avec le tableau de bord', () {
    expect(st().panes.length, 1);
    expect(st().panes.first.tabs.single.section, Section.dashboard);
  });

  test('ouvrir deux fois la même section ne duplique pas l\'onglet', () {
    ctl().openSection(Section.settings);
    ctl().openSection(Section.settings);
    expect(st().panes.first.tabs.length, 2);
    expect(st().panes.first.activeTab!.section, Section.settings);
  });

  test('deux documents ouvrent deux onglets', () {
    ctl().openSection(Section.editor, docId: 'a', title: 'A');
    ctl().openSection(Section.editor, docId: 'b', title: 'B');
    expect(st().panes.first.tabs.length, 3);
  });

  test('nouvelle colonne, puis fermeture supprime la colonne vide', () {
    ctl().openSection(Section.settings);
    final tabId = st().panes.first.activeTab!.id;
    ctl().splitToColumn(tabId);
    expect(st().panes.length, 2);
    expect(st().panes[1].tabs.single.id, tabId);
    ctl().closeTab(tabId);
    expect(st().panes.length, 1);
  });

  test('une colonne ne se divise pas avec un seul onglet', () {
    final tabId = st().panes.first.tabs.single.id;
    ctl().splitToColumn(tabId);
    expect(st().panes.length, 1);
  });

  test('déplacer un onglet vers une autre colonne', () {
    ctl().openSection(Section.settings);
    final tabId = st().panes.first.activeTab!.id;
    ctl().splitToColumn(tabId);
    ctl().openSection(Section.contracts);
    final contractsTab = st().activePane.activeTab!.id;
    final firstPane = st().panes.first.id;
    ctl().moveTab(contractsTab, firstPane);
    expect(st().panes.first.tabs.any((t) => t.id == contractsTab), isTrue);
  });

  test('détacher en fenêtre flottante puis remettre', () {
    ctl().openSection(Section.settings);
    final tabId = st().panes.first.activeTab!.id;
    ctl().floatTab(tabId);
    expect(st().floats.length, 1);
    expect(st().panes.first.tabs.any((t) => t.id == tabId), isFalse);
    ctl().moveFloat(tabId, const Offset(10, 5));
    ctl().dockFloat(tabId);
    expect(st().floats, isEmpty);
    expect(st().panes.first.tabs.any((t) => t.id == tabId), isTrue);
  });

  test('mode colonnes : chaque section s\'ouvre dans une nouvelle colonne', () {
    ctl().setMode(WindowMode.columns);
    ctl().openSection(Section.settings);
    ctl().openSection(Section.notes);
    expect(st().panes.length, 3);
    expect(st().activePane.activeTab!.section, Section.notes);
  });

  test('mode colonnes : 4 colonnes maximum', () {
    ctl().setMode(WindowMode.columns);
    for (final s in [Section.settings, Section.notes, Section.contracts, Section.documents]) {
      ctl().openSection(s);
    }
    expect(st().panes.length, kMaxColumns);
  });

  test('mode cascade : la nouvelle section devient une fenêtre', () {
    ctl().setMode(WindowMode.cascade);
    ctl().openSection(Section.notes);
    expect(st().floats.length, 1);
    expect(st().panes.first.tabs.length, 1);
    ctl().closeAllFloats();
    expect(st().floats, isEmpty);
  });

  test('revenir au mode onglets regroupe tout', () {
    ctl().setMode(WindowMode.columns);
    ctl().openSection(Section.settings);
    ctl().openSection(Section.notes);
    ctl().setMode(WindowMode.tabs);
    expect(st().panes.length, 1);
    expect(st().panes.first.tabs.length, 3);
  });

  test('mosaïque : jusqu\'à 6 fenêtres', () {
    ctl().setMode(WindowMode.tile);
    for (final s in [
      Section.settings, Section.notes, Section.contracts, Section.documents,
      Section.favorites, Section.templates, Section.help
    ]) {
      ctl().openSection(s);
    }
    expect(st().panes.length, kMaxTiles);
  });

  test('cascade : réorganise les onglets existants en fenêtres décalées', () {
    ctl().openSection(Section.settings);
    ctl().openSection(Section.notes);
    ctl().setMode(WindowMode.cascade);
    expect(st().floats.length, 3);
    expect(st().floats[1].pos, isNot(st().floats[0].pos));
  });

  test('tout fermer', () {
    ctl().openSection(Section.settings);
    ctl().closeAll();
    expect(st().panes.single.tabs, isEmpty);
    expect(st().floats, isEmpty);
  });
}
