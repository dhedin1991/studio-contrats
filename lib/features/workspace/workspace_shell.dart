import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import '../documents/document_list_page.dart';
import '../documents/document_repository.dart';
import 'workspace_controller.dart';
import 'workspace_models.dart';
import 'workspace_panes.dart';

/// Interface principale « terminal » : barre de menus, barre d'outils, navigateur à gauche,
/// onglets / colonnes / fenêtres flottantes au centre, historique en bas, barre d'état.
class WorkspacePage extends ConsumerWidget {
  const WorkspacePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspaceProvider);
    final settings = ref.watch(settingsProvider);
    final wide = MediaQuery.sizeOf(context).width >= 820;
    final panes = wide ? ws.panes : [ws.activePane];

    final center = Stack(
      children: [
        Row(
          children: [
            for (var i = 0; i < panes.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1),
              Expanded(
                child: PaneView(
                  key: ValueKey(panes[i].id),
                  pane: panes[i],
                  isActive: panes[i].id == ws.activePaneId,
                  multi: panes.length > 1,
                  canSplit: wide,
                ),
              ),
            ],
          ],
        ),
        for (final f in ws.floats) FloatingWindow(key: ValueKey('float-${f.tab.id}'), win: f),
      ],
    );

    if (!wide) {
      final active = ws.activePane.activeTab;
      return Scaffold(
        drawer: const Drawer(child: SafeArea(child: NavTree())),
        appBar: AppBar(
          toolbarHeight: 44,
          titleSpacing: 0,
          title: Text(active?.title ?? 'Studio Contrats',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          actions: [
            IconButton(
              tooltip: 'Zoom arrière',
              icon: const Icon(Icons.zoom_out, size: 20),
              onPressed: ref.read(settingsProvider.notifier).zoomOut,
            ),
            IconButton(
              tooltip: 'Zoom avant',
              icon: const Icon(Icons.zoom_in, size: 20),
              onPressed: ref.read(settingsProvider.notifier).zoomIn,
            ),
            _AllMenusButton(),
          ],
        ),
        body: Column(
          children: [
            Expanded(child: center),
            const StatusBar(compact: true),
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          const _MenuBar(),
          const Divider(height: 1),
          const _ToolBar(),
          const Divider(height: 1),
          Expanded(
            child: Row(
              children: [
                if (settings.showNavigator) ...[
                  const SizedBox(width: 204, child: NavTree()),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: center),
                      if (settings.showHistory) ...[
                        const Divider(height: 1),
                        const HistoryPanel(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const StatusBar(),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ menus

class _MenuItem {
  const _MenuItem(this.label, this.onTap, {this.checked}) : divider = false;
  const _MenuItem.divider()
      : label = '',
        onTap = null,
        checked = null,
        divider = true;

  final String label;
  final VoidCallback? onTap;
  final bool? checked;
  final bool divider;
}

List<(String, List<_MenuItem>)> _menus(BuildContext context, WidgetRef ref) {
  final ws = ref.read(workspaceProvider.notifier);
  final st = ref.read(settingsProvider.notifier);
  final s = ref.read(settingsProvider);
  final active = ref.read(workspaceProvider).activePane.activeTab;
  return [
    (
      'Fichier',
      [
        _MenuItem('Nouveau document…', () => promptNewDocument(context, ref)),
        _MenuItem('Ouvrir le bloc-notes', () => ws.openSection(Section.notes)),
        const _MenuItem.divider(),
        _MenuItem('Paramètres', () => ws.openSection(Section.settings)),
        const _MenuItem.divider(),
        _MenuItem("Fermer l'onglet actif", active == null ? null : () => ws.closeTab(active.id)),
      ],
    ),
    (
      'Affichage',
      [
        for (final m in WindowMode.values)
          _MenuItem('Fenêtres : ${m.label}', () => ws.setMode(m), checked: s.windowMode == m),
        const _MenuItem.divider(),
        _MenuItem('Zoom avant  (Ctrl +)', st.zoomIn),
        _MenuItem('Zoom arrière  (Ctrl −)', st.zoomOut),
        _MenuItem('Zoom 100 %  (Ctrl 0)', st.resetZoom),
        const _MenuItem.divider(),
        _MenuItem('Navigateur', () => st.setShowNavigator(!s.showNavigator),
            checked: s.showNavigator),
        _MenuItem('Panneau Historique', () => st.setShowHistory(!s.showHistory),
            checked: s.showHistory),
      ],
    ),
    (
      'Fenêtre',
      [
        _MenuItem('Ancrer les fenêtres flottantes', ws.dockAllFloats),
        _MenuItem('Fermer les fenêtres flottantes', ws.closeAllFloats),
      ],
    ),
    (
      'Aide',
      [
        _MenuItem('À propos', () => _about(context)),
      ],
    ),
  ];
}

void _about(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Studio Contrats'),
      content: const Text(
        'Logiciel personnel de création de contrats et de documents professionnels.\n\n'
        'Fenêtres : onglets (comme un navigateur), colonnes ou fenêtres flottantes — '
        'choix dans Affichage.\n'
        'Zoom : Ctrl + / Ctrl − / Ctrl 0, ou la barre d’état.',
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Fermer')),
      ],
    ),
  );
}

PopupMenuButton<int> _popup(List<_MenuItem> items, Widget child, {String? tooltip}) {
  return PopupMenuButton<int>(
    tooltip: tooltip ?? '',
    padding: EdgeInsets.zero,
    onSelected: (i) => items[i].onTap?.call(),
    itemBuilder: (_) => [
      for (var i = 0; i < items.length; i++)
        if (items[i].divider)
          const PopupMenuDivider(height: 8)
        else if (items[i].checked != null)
          CheckedPopupMenuItem<int>(
              value: i,
              checked: items[i].checked!,
              height: 30,
              enabled: items[i].onTap != null,
              child: Text(items[i].label))
        else
          PopupMenuItem<int>(
              value: i,
              height: 30,
              enabled: items[i].onTap != null,
              child: Text(items[i].label)),
    ],
    child: child,
  );
}

class _AllMenusButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Builder(builder: (context) {
      final groups = _menus(context, ref);
      final all = <_MenuItem>[
        for (var g = 0; g < groups.length; g++) ...[
          if (g > 0) const _MenuItem.divider(),
          ...groups[g].$2,
        ],
      ];
      return _popup(all, const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.more_vert, size: 20)));
    });
  }
}

class _MenuBar extends ConsumerWidget {
  const _MenuBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(settingsProvider.select((s) => s.windowMode));
    final ws = ref.read(workspaceProvider.notifier);
    return Container(
      height: 28,
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('Studio Contrats',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: scheme.onSurface)),
          ),
          Builder(builder: (context) {
            // Reconstruit à chaque ouverture : les cases cochées restent à jour.
            return Row(children: [
              for (final g in _menus(context, ref))
                _popup(
                  g.$2,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    child: Text(g.$1, style: const TextStyle(fontSize: 12)),
                  ),
                ),
            ]);
          }),
          const Spacer(),
          Text('Fenêtres :', style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
          const SizedBox(width: 6),
          for (final m in WindowMode.values) ...[
            _Chip(label: m.label, selected: m == mode, onTap: () => ws.setMode(m)),
            const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: selected ? scheme.primary : scheme.outline),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? scheme.onPrimary : scheme.onSurface)),
      ),
    );
  }
}

class _ToolBar extends ConsumerWidget {
  const _ToolBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 34,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          SizedBox(
            height: 24,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(fontSize: 12)),
              onPressed: () => promptNewDocument(context, ref),
              icon: const Icon(Icons.add, size: 15),
              label: const Text('Nouveau document'),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            height: 24,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(fontSize: 12)),
              onPressed: () => ref.read(workspaceProvider.notifier).openSection(Section.notes),
              icon: const Icon(Icons.sticky_note_2_outlined, size: 15),
              label: const Text('Bloc-notes'),
            ),
          ),
          const Spacer(),
          Text('Zoom', style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
          const SizedBox(width: 4),
          const ZoomControl(),
        ],
      ),
    );
  }
}

/// − [ 100 % ] + : zoom global de l'interface (70 % à 300 %).
class ZoomControl extends ConsumerWidget {
  const ZoomControl({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zoom = ref.watch(settingsProvider.select((s) => s.zoom));
    final st = ref.read(settingsProvider.notifier);
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: st.zoomOut,
          child: Padding(
              padding: const EdgeInsets.all(3), child: Icon(Icons.remove, size: 16, color: c)),
        ),
        PopupMenuButton<double>(
          tooltip: 'Zoom',
          padding: EdgeInsets.zero,
          onSelected: st.setZoom,
          itemBuilder: (_) => [
            for (final z in kZoomSteps)
              PopupMenuItem<double>(
                  value: z, height: 30, child: Text('${(z * 100).round()} %')),
          ],
          child: Container(
            width: 48,
            alignment: Alignment.center,
            child: Text('${(zoom * 100).round()} %',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
          ),
        ),
        InkWell(
          onTap: st.zoomIn,
          child: Padding(
              padding: const EdgeInsets.all(3), child: Icon(Icons.add, size: 16, color: c)),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ navigateur

String _navLabel(Section s) => switch (s) {
      Section.images => 'Images',
      Section.logos => 'Logos',
      Section.backgrounds => 'Arrière-plans',
      Section.headers => 'En-têtes',
      Section.stamps => 'Cachets',
      Section.signatures => 'Signatures',
      _ => s.label,
    };

class _NavGroup {
  const _NavGroup(this.id, this.label, this.items);

  final String id;
  final String label;
  final List<Section> items;
}

const _navTree = <Object>[
  Section.dashboard,
  _NavGroup('docs', 'Documents', [Section.contracts, Section.documents, Section.favorites]),
  Section.templates,
  _NavGroup('lib', 'Bibliothèque',
      [Section.images, Section.logos, Section.backgrounds, Section.headers]),
  _NavGroup('ateliers', 'Ateliers', [Section.stamps, Section.signatures]),
  Section.notes,
  Section.settings,
];

class NavTree extends ConsumerStatefulWidget {
  const NavTree({super.key});

  @override
  ConsumerState<NavTree> createState() => _NavTreeState();
}

class _NavTreeState extends ConsumerState<NavTree> {
  final Set<String> _open = {'docs', 'lib', 'ateliers'};

  void _go(Section s) {
    ref.read(workspaceProvider.notifier).openSection(s);
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold != null && scaffold.isDrawerOpen) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ws = ref.watch(workspaceProvider);
    final activeSection = ws.activePane.activeTab?.section;
    return Container(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 28,
            width: double.infinity,
            color: scheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            child: const Text('Navigateur',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                for (final n in _navTree)
                  if (n is Section)
                    _row(n, selected: n == activeSection, indent: 12)
                  else if (n is _NavGroup) ...[
                    InkWell(
                      onTap: () => setState(
                          () => _open.contains(n.id) ? _open.remove(n.id) : _open.add(n.id)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                        child: Row(children: [
                          Icon(_open.contains(n.id) ? Icons.expand_more : Icons.chevron_right,
                              size: 16, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(n.label, style: const TextStyle(fontSize: 12.5)),
                        ]),
                      ),
                    ),
                    if (_open.contains(n.id))
                      for (final s in n.items)
                        _row(s, selected: s == activeSection, indent: 30),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Section s, {required bool selected, required double indent}) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => _go(s),
      child: Container(
        height: 26,
        padding: EdgeInsets.only(left: indent, right: 8),
        color: selected ? scheme.primary.withAlpha(46) : null,
        child: Row(
          children: [
            Icon(s.icon, size: 15, color: selected ? scheme.primary : scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_navLabel(s),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ historique

class HistoryPanel extends ConsumerWidget {
  const HistoryPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final entries = ref.watch(activityProvider);
    return Container(
      height: 128,
      color: scheme.surface,
      child: Column(
        children: [
          Container(
            height: 26,
            color: scheme.surfaceContainerHighest,
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Row(
              children: [
                const Text('Historique',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                const Spacer(),
                InkWell(
                  onTap: () => ref.read(settingsProvider.notifier).setShowHistory(false),
                  child: const Padding(
                      padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 14)),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: entries.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => Center(child: Text('Erreur : $e')),
              data: (list) => list.isEmpty
                  ? Center(
                      child: Text('Aucune activité pour le moment.',
                          style: TextStyle(color: scheme.onSurfaceVariant)))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) => ActivityRow(entry: list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

Color activityColor(ColorScheme s, String kind) => switch (kind) {
      'created' => s.primary,
      'renamed' || 'status' => s.secondary,
      'deleted' => s.error,
      _ => s.onSurfaceVariant,
    };

class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.entry});

  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: activityColor(scheme, entry.kind), borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: Text(formatShort(entry.ts),
                style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
          ),
          Expanded(
              child: Text(entry.label,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ barre d'état

class StatusBar extends ConsumerWidget {
  const StatusBar({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final on = scheme.onPrimary;
    final total = ref.watch(statsProvider).valueOrNull?.total;
    final mode = ref.watch(settingsProvider.select((s) => s.windowMode));
    final style = TextStyle(fontSize: 11.5, color: on);
    return Container(
      height: 24,
      color: scheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Text('Prêt', style: style),
          const SizedBox(width: 14),
          Text('Mode hors connexion', style: style),
          if (!compact && total != null) ...[
            const SizedBox(width: 14),
            Text('$total document${total > 1 ? 's' : ''}', style: style),
          ],
          const Spacer(),
          if (!compact) ...[
            Text('Fenêtres : ${mode.label}', style: style),
            const SizedBox(width: 14),
          ],
          ZoomControl(color: on),
        ],
      ),
    );
  }
}
