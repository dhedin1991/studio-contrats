import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../core/shortcuts.dart';
import '../engine/layout.dart';
import '../engine/model.dart';
import '../export/export_dialog.dart';
import '../features/documents/document_repository.dart';
import 'decor.dart';
import 'history_dialog.dart';
import 'design_dialog.dart';
import '../engine/find_replace.dart';
import 'doc_controller.dart';
import 'find_dialog.dart';
import 'image_paste.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'elements_panel.dart';
import 'editor_toolbar.dart';
import 'page_preview.dart';
import 'paper_theme.dart';
import 'assistant_dialog.dart';
import 'fields_dialog.dart';
import '../features/templates/templates_page.dart' show saveAsTemplate;

/// Éditeur : rédaction à gauche, aperçu A4 fidèle à droite (onglets sur petit écran).
class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, required this.docId});

  final String docId;

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> with WidgetsBindingObserver {
  late final DocumentRepository _repo;
  DocController? _doc;
  LayoutResult? _layout;
  Timer? _layoutTimer;
  Timer? _saveTimer;
  DateTime _lastSnapshot = DateTime.fromMillisecondsSinceEpoch(0);
  bool _dirty = false;
  String _status = '';
  String? _error;
  double _zoom = 1.0;
  bool _showPreview = false;
  bool _showPanel = false;
  String _title = 'Document';

  @override
  void initState() {
    super.initState();
    _repo = ref.read(documentRepositoryProvider);
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      final rec = await _repo.get(widget.docId);
      if (rec != null) _title = rec.title;
      final content = await _repo.loadContent(widget.docId);
      if (content == null) {
        if (mounted) setState(() => _error = 'Document introuvable.');
        return;
      }
      final model = DocModel.fromJsonString(content);
      final doc = DocController(model, onChanged: _onChanged);
      if (!mounted) {
        doc.dispose();
        return;
      }
      setState(() {
        _doc = doc;
        _layout = paginate(model);
        _status = 'Enregistré';
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Ouverture impossible : $e');
    }
  }

  /// Affiche les versions enregistrées et permet d'y revenir (l'état actuel est gardé).
  Future<void> _history() async {
    _saveTimer?.cancel();
    await _save();
    final versions = await _repo.versions(widget.docId);
    if (!mounted) return;
    final chosen = await showVersionHistory(context, versions, currentContent: _doc?.model.toJsonString());
    if (chosen == null) return;
    final content = await _repo.restoreVersion(widget.docId, chosen.id);
    if (content == null || !mounted) return;
    final old = _doc;
    setState(() {
      _doc = null;
      _layout = null;
    });
    old?.dispose();
    _dirty = false;
    ref.read(documentsRevisionProvider.notifier).state++;
    await _load();
  }

  void _onChanged() {
    _dirty = true;
    _layoutTimer?.cancel();
    _layoutTimer = Timer(const Duration(milliseconds: 120), _relayout);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
    if (mounted && _status != 'Modifications en cours…') {
      setState(() => _status = 'Modifications en cours…');
    }
  }

  void _relayout() {
    final d = _doc;
    if (!mounted || d == null) return;
    setState(() => _layout = paginate(d.snapshot()));
  }

  Future<void> _save() async {
    final d = _doc;
    if (d == null || !_dirty) return;
    final json = d.snapshot().toJsonString();
    _dirty = false;
    final now = DateTime.now();
    final snap = now.difference(_lastSnapshot) > const Duration(minutes: 5);
    if (snap) _lastSnapshot = now;
    try {
      await _repo.saveContent(widget.docId, json, snapshot: snap);
      if (mounted) {
        ref.read(documentsRevisionProvider.notifier).state++;
        setState(() => _status = 'Enregistré');
      }
    } catch (e) {
      _dirty = true;
      if (mounted) setState(() => _status = "Erreur d'enregistrement : $e");
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _saveTimer?.cancel();
      _save();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _layoutTimer?.cancel();
    _saveTimer?.cancel();
    final d = _doc;
    if (d != null && _dirty) {
      // Dernier enregistrement : l'onglet est fermé sans perte.
      unawaited(_repo.saveContent(widget.docId, d.snapshot().toJsonString(), snapshot: true));
    }
    d?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return Center(child: Text(_error!));
    final doc = _doc;
    final layout = _layout;
    if (doc == null || layout == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // Images décodées des éléments, en-tête compris.
    final images = <String, ui.Image>{};
    for (final id in PageDecor.assetIds(doc.model)) {
      final img = ref.watch(assetImageProvider(id)).valueOrNull;
      if (img != null) images[id] = img;
    }
    final paperMode = ref.watch(settingsProvider.select((s) => s.paper));
    final darkPaper = paperMode == PaperMode.sombre || (paperMode == PaperMode.auto && Theme.of(context).brightness == Brightness.dark);
    doc.setPaperDark(darkPaper);
    final editor = CallbackShortcuts(
      bindings: _bindings(doc),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 900;
        final preview = PagePreview(layout: layout, zoom: _zoom, doc: doc, images: images, darkPaper: darkPaper);
        return Column(
          children: [
            EditorToolbar(doc: doc, onOpenLayers: () => _openLayers(wide, images), onPasteImage: () => pasteClipboardImage(context, ref, doc)),
            const Divider(height: 1),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: _EditArea(doc: doc, dark: darkPaper)),
                        const VerticalDivider(width: 1),
                        Expanded(child: preview),
                        if (_showPanel) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(width: 300, child: ElementsPanel(doc: doc, images: images)),
                        ],
                      ],
                    )
                  : (_showPreview ? preview : _EditArea(doc: doc, dark: darkPaper)),
            ),
            const Divider(height: 1),
            _statusBar(layout, wide, doc, images),
          ],
        );
      }),
    );
    if (defaultTargetPlatform != TargetPlatform.windows) return editor;
    return DropTarget(
      onDragDone: (d) async {
        for (final f in d.files) {
          final n = f.name.toLowerCase();
          if (!(n.endsWith('.png') || n.endsWith('.jpg') || n.endsWith('.jpeg') || n.endsWith('.gif') || n.endsWith('.webp') || n.endsWith('.bmp'))) continue;
          final bytes = await f.readAsBytes();
          if (!mounted) return;
          await insertImageBytes(context, ref, doc, bytes, f.name.replaceAll(RegExp(r'\.[^.]+$'), ''));
        }
      },
      child: editor,
    );
  }

  Map<ShortcutActivator, VoidCallback> _bindings(DocController doc) {
    final map = <ShortcutActivator, VoidCallback>{};
    void on(String id, VoidCallback f) {
      final s = kEditorShortcuts.firstWhere((e) => e.id == id);
      map[s.activator] = f;
    }

    void nudge(double dx, double dy) {
      final id = doc.selectedId;
      if (id != null) doc.moveElement(id, dx, dy);
    }

    on('save', () {
      _saveTimer?.cancel();
      _save();
    });
    on('find', () => showFindReplace(context, doc, replace: false));
    on('replace', () => showFindReplace(context, doc));
    on('pasteImage', () => pasteClipboardImage(context, ref, doc));
    on('undo', doc.undo);
    on('redo', doc.redo);
    for (final a in kShortcutAliases['redo'] ?? const <SingleActivator>[]) {
      map[a] = doc.redo;
    }
    on('bold', () => doc.applyCharStyle((s) => s.copyWith(bold: !doc.currentStyle.bold)));
    on('italic', () => doc.applyCharStyle((s) => s.copyWith(italic: !doc.currentStyle.italic)));
    on('underline',
        () => doc.applyCharStyle((s) => s.copyWith(underline: !doc.currentStyle.underline)));
    on('alignLeft', () => doc.setAlign(ParaAlign.left));
    on('alignCenter', () => doc.setAlign(ParaAlign.center));
    on('alignRight', () => doc.setAlign(ParaAlign.right));
    on('alignJustify', () => doc.setAlign(ParaAlign.justify));
    on('pageBreak', doc.insertPageBreak);
    on('bullets', () => doc.toggleList(ListKind.bullet));
    on('numbered', () => doc.toggleList(ListKind.numbered));
    on('panel', () => setState(() => _showPanel = !_showPanel));
    on('dupElement', () {
      final id = doc.selectedId;
      if (id != null) doc.duplicateElement(id);
    });
    on('delElement', () {
      final id = doc.selectedId;
      if (id != null) doc.removeElement(id);
    });
    on('deselect', () => doc.select(null));
    on('nudgeLeft', () => nudge(-1, 0));
    on('nudgeRight', () => nudge(1, 0));
    on('nudgeUp', () => nudge(0, -1));
    on('nudgeDown', () => nudge(0, 1));
    return map;
  }

  void _openLayers(bool wide, Map<String, ui.Image> images) {
    final doc = _doc;
    if (doc == null) return;
    if (wide) {
      setState(() => _showPanel = !_showPanel);
    } else {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: ElementsPanel(doc: doc, images: images),
        ),
      );
    }
  }

  Widget _statusBar(LayoutResult layout, bool wide, DocController doc, Map<String, ui.Image> images) {
    final scheme = Theme.of(context).colorScheme;
    // Sur téléphone : boutons réduits à leur icône (l'étiquette reste en info-bulle).
    Widget bar(IconData icon, String label, VoidCallback onTap) => wide
        ? TextButton.icon(onPressed: onTap, icon: Icon(icon, size: 16), label: Text(label))
        : IconButton(tooltip: label, visualDensity: VisualDensity.compact, onPressed: onTap, icon: Icon(icon, size: 20));
    return Container(
      height: 36,
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$_status · ${layout.pageCount} page${layout.pageCount > 1 ? 's' : ''} · ${wordCount(doc.model)} mots',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.onSurface.withAlpha(170)),
            ),
          ),
          bar(Icons.ios_share, 'Exporter', () => showExportDialog(context, doc, _title)),
          bar(Icons.layers_outlined, 'Calques', () => _openLayers(wide, images)),
          PopupMenuButton<String>(
            tooltip: 'Champs, assistant, modèle',
            onSelected: (v) async {
              switch (v) {
                case 'find':
                  await showFindReplace(context, doc);
                case 'fields':
                  await showFieldsDialog(context, doc);
                case 'assistant':
                  await showAssistantDialog(context, doc);
                case 'design':
                  await showDesignDialog(context, doc);
                case 'history':
                  await _history();
                case 'export':
                  await showExportDialog(context, doc, _title);
                case 'template':
                  final ok = await saveAsTemplate(context, ref, doc.snapshot());
                  if (ok && mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Modèle enregistré dans « Mes modèles ».')));
                  }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'find', child: Text('Rechercher et remplacer…  (Ctrl+H)')),
              PopupMenuItem(value: 'fields', child: Text('Champs automatiques…')),
              PopupMenuItem(value: 'assistant', child: Text('Assistant de rédaction…')),
              PopupMenuItem(value: 'template', child: Text('Enregistrer comme modèle…')),
              PopupMenuItem(value: 'design', child: Text('Design du document…')),
              PopupMenuItem(value: 'history', child: Text('Historique des versions…')),
              PopupMenuItem(value: 'export', child: Text('Exporter (PDF, Word)…')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.auto_fix_high_outlined, size: 18),
                if (wide) ...[
                  const SizedBox(width: 4),
                  const Text('Outils', style: TextStyle(fontSize: 13)),
                ],
              ]),
            ),
          ),
          Builder(builder: (context) {
            final mode = ref.watch(settingsProvider.select((s) => s.paper));
            final dark = mode == PaperMode.sombre || (mode == PaperMode.auto && Theme.of(context).brightness == Brightness.dark);
            return bar(Icons.contrast, dark ? 'Papier blanc (couleurs réelles)' : 'Papier sombre (confort)',
                () => ref.read(settingsProvider.notifier).setPaper(dark ? PaperMode.blanc : PaperMode.sombre));
          }),
          if (!wide)
            bar(_showPreview ? Icons.edit : Icons.visibility_outlined, _showPreview ? 'Rédaction' : 'Aperçu A4',
                () => setState(() => _showPreview = !_showPreview)),
          IconButton(
            tooltip: "Réduire l'aperçu",
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.zoom_out, size: 18),
            onPressed: () => setState(() => _zoom = (_zoom - 0.25).clamp(0.5, 3.0)),
          ),
          Text('${(_zoom * 100).round()} %', style: const TextStyle(fontSize: 12)),
          IconButton(
            tooltip: "Agrandir l'aperçu",
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.zoom_in, size: 18),
            onPressed: () => setState(() => _zoom = (_zoom + 0.25).clamp(0.5, 3.0)),
          ),
        ],
      ),
    );
  }
}

/// Champ de rédaction sans aucun cadre ni fond : le thème de l'application (cadres arrondis)
/// ne doit jamais s'appliquer à la page A4.
InputDecoration _editorDecoration({String? hint, bool dark = false}) => InputDecoration(
      isCollapsed: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      hintText: hint,
      hintStyle: TextStyle(color: dark ? Colors.white38 : Colors.black38),
    );

class _EditArea extends StatelessWidget {
  const _EditArea({required this.doc, this.dark = false});

  final DocController doc;

  /// Papier sombre : affichage seulement, le document garde ses couleurs réelles.
  final bool dark;


  @override
  Widget build(BuildContext context) {
    return Container(
      color: paperBackground(dark: dark),
      child: AnimatedBuilder(
        animation: doc,
        builder: (context, _) {
          final blocks = doc.model.blocks;
          final numbers = <int>[];
          var n = 0;
          for (final b in blocks) {
            if (b is Paragraph && b.list == ListKind.numbered) {
              n++;
              numbers.add(n);
            } else {
              n = 0;
              numbers.add(0);
            }
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(4, 12, 16, 160),
            itemCount: blocks.length,
            itemBuilder: (_, i) => _BlockTile(
              key: ValueKey(blocks[i].id),
              doc: doc,
              block: blocks[i],
              index: i,
              number: numbers[i],
              dark: dark,
            ),
          );
        },
      ),
    );
  }
}

class _BlockTile extends StatelessWidget {
  const _BlockTile({
    super.key,
    required this.doc,
    required this.block,
    required this.index,
    required this.number,
    this.dark = false,
  });

  final DocController doc;
  final Block block;
  final int index;
  final int number;

  /// Papier sombre : affichage seulement.
  final bool dark;

  Color get _ink => dark ? Colors.white : Colors.black;
  Color get _faint => dark ? Colors.white38 : Colors.black38;
  Color get _mid => dark ? Colors.white60 : Colors.black54;


  @override
  Widget build(BuildContext context) {
    final b = block;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _gutter(context),
        Expanded(
          child: switch (b) {
            Paragraph() => _paragraph(b),
            TableBlock() => _table(b),
            _ => _pageBreak(context),
          },
        ),
      ],
    );
  }

  Widget _gutter(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Options du bloc',
      padding: EdgeInsets.zero,
      // Pas d'IconButton : sa hauteur minimale (48) écartait inutilement tous les paragraphes.
      child: SizedBox(
        width: 28,
        height: 24,
        child: Icon(Icons.more_vert, size: 16, color: _faint),
      ),
      onSelected: (v) {
        switch (v) {
          case 'add':
            doc.insertParagraphAfter(block.id);
          case 'up':
            doc.moveBlock(block.id, -1);
          case 'down':
            doc.moveBlock(block.id, 1);
          case 'merge':
            doc.mergeWithPrevious(block.id);
          case 'delete':
            doc.deleteBlock(block.id);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'add', child: Text('Ajouter un paragraphe dessous')),
        const PopupMenuItem(value: 'up', child: Text('Monter')),
        const PopupMenuItem(value: 'down', child: Text('Descendre')),
        if (block is Paragraph && index > 0 && doc.model.blocks[index - 1] is Paragraph)
          const PopupMenuItem(value: 'merge', child: Text('Fusionner avec le précédent')),
        const PopupMenuItem(value: 'delete', child: Text('Supprimer ce bloc')),
      ],
    );
  }

  Widget _paragraph(Paragraph p) {
    final ctl = doc.controllerFor(p.id, p.runs, lineHeight: p.lineHeight);
    final focus = doc.focusNodeFor(p.id);
    final style = toTextStyle(ctl.typing, lineHeight: p.lineHeight, map: dark ? paperColor : null);
    final isOnlyEmpty = doc.model.blocks.length == 1 && ctl.text.isEmpty;
    final marker = switch (p.list) {
      ListKind.bullet => '•',
      ListKind.numbered => '$number.',
      ListKind.none => null,
    };
    return Padding(
      padding: EdgeInsets.only(
        left: p.indent,
        top: p.spaceBefore.clamp(0, 14).toDouble(),
        bottom: p.spaceAfter.clamp(0, 10).toDouble(),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (marker != null) SizedBox(width: kListIndent, child: Text(marker, style: style)),
          Expanded(
            child: TextField(
              controller: ctl,
              focusNode: focus,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textAlign: toTextAlign(p.align),
              style: style,
              cursorColor: _ink,
              decoration: _editorDecoration(
                hint: isOnlyEmpty ? 'Écrivez votre document ici…' : null,
                dark: dark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(TableBlock t) {
    if (t.spans.isNotEmpty) return _spannedTable(t);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Table(
        border: TableBorder.all(color: _faint, width: 0.7),
        columnWidths: {for (var i = 0; i < t.colCount; i++) i: FlexColumnWidth(t.fractions[i])},
        children: [
          for (var r = 0; r < t.rowCount; r++)
            TableRow(children: [
              for (var c = 0; c < t.colCount; c++) _cell(t, r, c),
            ]),
        ],
      ),
    );
  }

  /// Tableau avec cellules fusionnées : une rangée de cellules de largeurs proportionnelles.
  Widget _spannedTable(TableBlock t) {
    final fr = t.fractions;
    final side = BorderSide(color: _faint, width: 0.7);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(left: side, top: side)),
        child: Column(children: [
          for (var r = 0; r < t.rowCount; r++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var c = 0; c < t.colCount; c++)
                  if (!t.isCovered(r, c))
                    Expanded(
                      flex: (([for (var k = c; k < c + t.spanAt(r, c); k++) fr[k]].reduce((a, b) => a + b)) * 10000).round(),
                      child: DecoratedBox(
                        decoration: BoxDecoration(border: Border(right: side, bottom: side)),
                        child: _cell(t, r, c),
                      ),
                    ),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _cell(TableBlock t, int r, int c) {
    final key = DocController.cellKey(t.id, r, c);
    final ctl = doc.controllerFor(key, t.cells[r][c]);
    return Padding(
      padding: const EdgeInsets.all(4),
      child: TextField(
        controller: ctl,
        focusNode: doc.focusNodeFor(key),
        maxLines: null,
        style: toTextStyle(ctl.typing, map: dark ? paperColor : null),
        cursorColor: _ink,
        decoration: _editorDecoration(dark: dark),
      ),
    );
  }

  Widget _pageBreak(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Divider(color: _faint)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('Saut de page',
                style: TextStyle(color: _mid, fontSize: 12)),
          ),
          Expanded(child: Divider(color: _faint)),
        ],
      ),
    );
  }
}
