import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import '../documents/document_list_page.dart';
import '../../core/widgets/app_logo.dart';
import '../security/security_providers.dart';
import 'app_actions.dart';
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
        _paneLayout(panes, ws.activePaneId, wide && settings.windowMode == WindowMode.tile, wide),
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

Widget _paneLayout(List<Pane> panes, String activeId, bool tile, bool wide) {
  Widget view(Pane p) => PaneView(
        key: ValueKey(p.id),
        pane: p,
        isActive: p.id == activeId,
        multi: panes.length > 1,
        canSplit: wide,
      );
  Widget row(List<Pane> ps) => Row(children: [
        for (var i = 0; i < ps.length; i++) ...[
          if (i > 0) const VerticalDivider(width: 1),
          Expanded(child: view(ps[i])),
        ],
      ]);
  if (!tile || panes.length < 3) return row(panes);
  // Mosaïque : grille de colonnes × lignes.
  final cols = panes.length <= 4 ? 2 : 3;
  final rows = <List<Pane>>[
    for (var i = 0; i < panes.length; i += cols)
      panes.sublist(i, i + cols > panes.length ? panes.length : i + cols),
  ];
  return Column(children: [
    for (var r = 0; r < rows.length; r++) ...[
      if (r > 0) const Divider(height: 1),
      Expanded(child: row(rows[r])),
    ],
  ]);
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
        _MenuItem('Ouvrir un contrat Word, PDF ou texte…', () => importDocumentFile(context, ref)),
        _MenuItem('Mes documents', () => ws.openSection(Section.documents)),
        const _MenuItem.divider(),
        _MenuItem("Fermer l'onglet actif", active == null ? null : () => ws.closeTab(active.id)),
        _MenuItem('Tout fermer', ws.closeAll),
      ],
    ),
    (
      'Affichage',
      [
        _MenuItem('Zoom avant  (Ctrl +)', st.zoomIn),
        _MenuItem('Zoom arrière  (Ctrl −)', st.zoomOut),
        _MenuItem('Zoom 100 %  (Ctrl 0)', st.resetZoom),
        const _MenuItem.divider(),
        for (final d in Density.values)
          _MenuItem('Densité : ${d.label}', () => st.setDensity(d), checked: s.density == d),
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
        for (final m in WindowMode.values)
          _MenuItem(m.label, () => ws.setMode(m), checked: s.windowMode == m),
        const _MenuItem.divider(),
        _MenuItem('Ancrer les fenêtres flottantes', ws.dockAllFloats),
        _MenuItem('Tout fermer', ws.closeAll),
      ],
    ),
    (
      'Outils',
      [
        _MenuItem('Tableau de bord', () => ws.openSection(Section.dashboard)),
        _MenuItem('Bloc-notes', () => ws.openSection(Section.notes)),
        _MenuItem('Factures et virements', () => ws.openSection(Section.billing)),
        _MenuItem('Clients et partenaires', () => ws.openSection(Section.contacts)),
        _MenuItem('Registre des contrats', () => ws.openSection(Section.register)),
        _MenuItem('Atelier de cachets', () => ws.openSection(Section.stamps)),
        _MenuItem('Atelier de signatures', () => ws.openSection(Section.signatures)),
        _MenuItem("Bibliothèque d'images", () => ws.openSection(Section.images)),
        const _MenuItem.divider(),
        _MenuItem('Verrouiller maintenant', () => ref.read(lockProvider.notifier).lock()),
        _MenuItem('Sauvegarde et synchronisation', () => ws.openSection(Section.backup)),
        _MenuItem('Paramètres', () => ws.openSection(Section.settings)),
      ],
    ),
    (
      'Aide',
      [
        _MenuItem("Mode d'emploi", () => ws.openSection(Section.help)),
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
    return Container(
      height: 34,
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          const AppLogo(size: 20),
          const SizedBox(width: 8),
          Text('Studio Contrats',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: scheme.onSurface)),
          const SizedBox(width: 12),
          Builder(builder: (context) {
            // Reconstruit à chaque ouverture : les cases cochées restent à jour.
            return Row(children: [
              for (final g in _menus(context, ref))
                _popup(
                  g.$2,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                    child: Text(g.$1, style: const TextStyle(fontSize: 12.5)),
                  ),
                ),
            ]);
          }),
          const Spacer(),
          const SizedBox(width: 360, child: GlobalSearch()),
          const Spacer(),
          IconButton(
            tooltip: 'Verrouiller',
            visualDensity: VisualDensity.compact,
            iconSize: 17,
            onPressed: () => ref.read(lockProvider.notifier).lock(),
            icon: const Icon(Icons.lock_outline),
          ),
        ],
      ),
    );
  }
}

class _Hit {
  const _Hit(this.label, this.sub, this.icon, this.open);

  final String label;
  final String sub;
  final IconData icon;
  final VoidCallback open;
}

/// Barre de recherche globale : documents et rubriques du logiciel.
class GlobalSearch extends ConsumerStatefulWidget {
  const GlobalSearch({super.key});

  @override
  ConsumerState<GlobalSearch> createState() => _GlobalSearchState();
}

class _GlobalSearchState extends ConsumerState<GlobalSearch> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 500), _ctrl.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RawAutocomplete<_Hit>(
      focusNode: ref.watch(searchFocusProvider),
      textEditingController: _ctrl,
      displayStringForOption: (h) => h.label,
      optionsBuilder: (v) async {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<_Hit>.empty();
        final ws = ref.read(workspaceProvider.notifier);
        final hits = <_Hit>[
          for (final s in Section.values)
            if (s.inNav && s.label.toLowerCase().contains(q.toLowerCase()))
              _Hit(s.label, 'Rubrique', s.icon, () => ws.openSection(s)),
        ];
        final docs = await ref.read(documentRepositoryProvider).list(query: q, limit: 8);
        for (final d in docs) {
          hits.add(_Hit(d.title, '${d.categoryLabel} · ${formatShort(d.updatedAt)}',
              Icons.description_outlined, () => openDocument(ref, d)));
        }
        return hits;
      },
      onSelected: (h) => h.open(),
      fieldViewBuilder: (context, ctrl, focus, _) => SizedBox(
        height: 26,
        child: TextField(
          controller: ctrl,
          focusNode: focus,
          style: const TextStyle(fontSize: 12.5),
          decoration: InputDecoration(
            hintText: 'Rechercher un document ou une rubrique…',
            hintStyle: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            prefixIcon: const Icon(Icons.search, size: 16),
            prefixIconConstraints: const BoxConstraints(minWidth: 30),
            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
          ),
        ),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: scheme.surfaceContainerHighest,
          elevation: 6,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6), side: BorderSide(color: scheme.outline)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360, maxHeight: 260),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final h in options)
                  ListTile(
                    dense: true,
                    leading: Icon(h.icon, size: 16),
                    title: Text(h.label, overflow: TextOverflow.ellipsis),
                    subtitle: Text(h.sub, style: const TextStyle(fontSize: 11)),
                    onTap: () => onSelected(h),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolBar extends ConsumerWidget {
  const _ToolBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(settingsProvider.select((s) => s.windowMode));
    final ws = ref.read(workspaceProvider.notifier);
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
            child: Tooltip(
              message: 'Ouvrir un contrat Word, PDF ou texte',
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(fontSize: 12)),
                onPressed: () => importDocumentFile(context, ref),
                icon: const Icon(Icons.file_open_outlined, size: 15),
                label: MediaQuery.sizeOf(context).width < 760 ? const SizedBox.shrink() : const Text('Ouvrir un contrat'),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            height: 24,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(fontSize: 12)),
              onPressed: () => ws.openSection(Section.notes),
              icon: const Icon(Icons.sticky_note_2_outlined, size: 15),
              label: const Text('Bloc-notes'),
            ),
          ),
          const Spacer(),
          // Disposition des fenêtres : un seul groupe d'icônes, le mode actif est surligné.
          for (final m in WindowMode.values)
            _IconToggle(
              tooltip: m.label,
              icon: m.icon,
              selected: m == mode,
              onTap: () => ws.setMode(m),
            ),
          Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 6), color: scheme.outline),
          _IconToggle(
              tooltip: 'Tout fermer',
              icon: Icons.clear_all,
              selected: false,
              onTap: ws.closeAll),
          Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 6), color: scheme.outline),
          const ZoomControl(),
        ],
      ),
    );
  }
}

class _IconToggle extends StatelessWidget {
  const _IconToggle(
      {required this.tooltip, required this.icon, required this.selected, required this.onTap});

  final String tooltip;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 28,
          height: 24,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 16, color: selected ? scheme.onPrimary : scheme.onSurface),
        ),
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
  _NavGroup('docs', 'Documents', [Section.contracts, Section.documents, Section.favorites, Section.drafts, Section.trash]),
  Section.templates,
  Section.billing,
  Section.contacts,
  Section.register,
  _NavGroup('lib', 'Bibliothèque',
      [Section.images, Section.logos, Section.backgrounds, Section.headers]),
  _NavGroup('ateliers', 'Ateliers', [Section.stamps, Section.signatures]),
  Section.notes,
  Section.backup,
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
