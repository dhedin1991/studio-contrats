import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../editor/editor_page.dart';
import '../dashboard/dashboard_page.dart';
import '../documents/document_list_page.dart';
import '../assets/asset_library_page.dart';
import '../assets/headers_page.dart';
import '../help/help_page.dart';
import '../signatures/signature_workshop_page.dart';
import '../stamps/stamp_workshop_page.dart';
import '../templates/templates_page.dart';
import '../notes/notes_page.dart';
import '../settings/settings_page.dart';
import 'workspace_controller.dart';
import 'workspace_models.dart';

bool get _isDesktop => const {
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);

class PaneView extends ConsumerWidget {
  const PaneView({
    super.key,
    required this.pane,
    required this.isActive,
    required this.multi,
    required this.canSplit,
  });

  final Pane pane;
  final bool isActive;
  final bool multi;
  final bool canSplit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(workspaceProvider.notifier);
    final active = pane.activeTab;
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => notifier.moveTab(d.data, pane.id),
      builder: (context, candidate, _) => Listener(
        onPointerDown: (_) => notifier.setActivePane(pane.id),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: candidate.isNotEmpty ? scheme.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              _TabStrip(
                pane: pane,
                highlight: multi && isActive,
                canSplit: canSplit,
              ),
              Expanded(
                child: active == null
                    ? const Center(child: Text('Aucun onglet ouvert'))
                    : KeyedSubtree(
                        key: ValueKey(active.id),
                        child: TabContent(tab: active),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabStrip extends ConsumerWidget {
  const _TabStrip({required this.pane, required this.highlight, required this.canSplit});

  final Pane pane;
  final bool highlight;
  final bool canSplit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(workspaceProvider.notifier);
    final active = pane.activeTab;
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        border: Border(
          top: BorderSide(
              color: highlight ? scheme.primary : Colors.transparent, width: 2),
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final t in pane.tabs)
                  _TabChip(
                    tab: t,
                    selected: t.id == active?.id,
                    onTap: () => notifier.activateTab(pane.id, t.id),
                    onClose: () => notifier.closeTab(t.id),
                  ),
              ],
            ),
          ),
          if (active != null)
            PopupMenuButton<String>(
              tooltip: "Options de l'onglet",
              icon: const Icon(Icons.more_vert, size: 18),
              onSelected: (v) {
                switch (v) {
                  case 'split':
                    notifier.splitToColumn(active.id);
                  case 'float':
                    notifier.floatTab(active.id);
                  case 'close':
                    notifier.closeTab(active.id);
                }
              },
              itemBuilder: (_) => [
                if (canSplit && pane.tabs.length > 1)
                  const PopupMenuItem(
                      value: 'split', child: Text('Afficher dans une nouvelle colonne')),
                if (canSplit)
                  const PopupMenuItem(
                      value: 'float', child: Text('Détacher en fenêtre flottante')),
                const PopupMenuItem(value: 'close', child: Text("Fermer l'onglet")),
              ],
            ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.tab,
    required this.selected,
    required this.onTap,
    required this.onClose,
  });

  final WorkTab tab;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onClose;

  Widget _chip(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 220, minWidth: 100),
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: selected ? scheme.surface : null,
        border: Border(
          right: BorderSide(color: scheme.outlineVariant),
          bottom: BorderSide(
              color: selected ? scheme.primary : Colors.transparent, width: 2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tab.section.icon, size: 15, color: selected ? scheme.primary : null),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tab.title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
          InkWell(
            onTap: onClose,
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.close, size: 14),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feedback = Material(
      elevation: 4,
      child: SizedBox(height: 36, child: _chip(context)),
    );
    final child = GestureDetector(onTap: onTap, child: _chip(context));
    return _isDesktop
        ? Draggable<String>(data: tab.id, feedback: feedback, child: child)
        : LongPressDraggable<String>(data: tab.id, feedback: feedback, child: child);
  }
}

class FloatingWindow extends ConsumerWidget {
  const FloatingWindow({super.key, required this.win});

  final FloatWin win;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(workspaceProvider.notifier);
    final maxW = MediaQuery.sizeOf(context).width - 16;
    final width = win.size.width > maxW ? maxW : win.size.width;
    return Positioned(
      left: win.pos.dx,
      top: win.pos.dy,
      width: width,
      height: win.size.height,
      child: Listener(
        onPointerDown: (_) => notifier.bringToFront(win.tab.id),
        child: Material(
          elevation: 12,
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: scheme.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Column(
                children: [
                  GestureDetector(
                    onDoubleTap: () => notifier.dockFloat(win.tab.id),
                    onPanUpdate: (d) => notifier.moveFloat(win.tab.id, d.delta),
                    child: Container(
                      height: 30,
                      color: scheme.surfaceContainerHighest,
                      padding: const EdgeInsets.only(left: 12),
                      child: Row(
                        children: [
                          Icon(win.tab.section.icon, size: 15),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(win.tab.title,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ),
                          IconButton(
                            tooltip: 'Remettre dans la colonne',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.dock, size: 16),
                            onPressed: () => notifier.dockFloat(win.tab.id),
                          ),
                          IconButton(
                            tooltip: 'Fermer',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => notifier.closeTab(win.tab.id),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                  Expanded(child: TabContent(tab: win.tab)),
                ],
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onPanUpdate: (d) => notifier.resizeFloat(win.tab.id, d.delta),
                  child: const MouseRegion(
                    cursor: SystemMouseCursors.resizeDownRight,
                    child: Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.south_east, size: 14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TabContent extends StatelessWidget {
  const TabContent({super.key, required this.tab});

  final WorkTab tab;

  @override
  Widget build(BuildContext context) {
    return switch (tab.section) {
      Section.dashboard => const DashboardPage(),
      Section.contracts => const DocumentListPage(
          title: 'Mes contrats', categories: ['contrat', 'convention', 'accord']),
      Section.documents => const DocumentListPage(title: 'Mes documents'),
      Section.favorites =>
        const DocumentListPage(title: 'Favoris', favoritesOnly: true),
      Section.drafts =>
        const DocumentListPage(title: 'Brouillons', status: 'brouillon'),
      Section.trash => const DocumentListPage(title: 'Corbeille', trash: true),
      Section.images => const AssetLibraryPage(kind: 'image'),
      Section.logos => const AssetLibraryPage(kind: 'logo'),
      Section.backgrounds => const AssetLibraryPage(kind: 'background'),
      Section.headers => const HeadersPage(),
      Section.stamps => const StampWorkshopPage(),
      Section.signatures => const SignatureWorkshopPage(),
      Section.templates => const TemplatesPage(),
      Section.notes => const NotesPage(),
      Section.help => const HelpPage(),
      Section.settings => const SettingsPage(),
      Section.editor => EditorPage(docId: tab.docId!),
      _ => _ComingSoon(section: tab.section),
    };
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.section});

  final Section section;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(section.icon, size: 44, color: scheme.primary),
          const SizedBox(height: 14),
          Text(section.label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Module prévu — ${section.phase}',
              style: TextStyle(color: scheme.onSurface.withAlpha(150))),
        ],
      ),
    );
  }
}
