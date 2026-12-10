import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/elements.dart';
import '../features/assets/asset_picker.dart';
import '../features/assets/asset_repository.dart';
import 'doc_controller.dart';
import '../core/providers.dart';
import '../features/signatures/signature_insert.dart';
import '../features/signatures/signature_workshop_page.dart';
import '../features/stamps/stamp_workshop_page.dart';
import 'header_dialog.dart';

const _wmColors = <int>[0xFF808080, 0xFF000000, 0xFFC0392B, 0xFF1F5FD6, 0xFF1E8449, 0xFFA8842C];

/// Panneau « Calques » : ajouter des images, arrière-plans, filigranes, en-tête, pied de page,
/// et régler chaque élément (position, taille, rotation, transparence, calque, verrou, pages).
class ElementsPanel extends ConsumerStatefulWidget {
  const ElementsPanel({super.key, required this.doc, this.images = const {}});

  final DocController doc;
  final Map<String, ui.Image> images;

  @override
  ConsumerState<ElementsPanel> createState() => _ElementsPanelState();
}

class _ElementsPanelState extends ConsumerState<ElementsPanel> {
  DocController get doc => widget.doc;

  Future<void> _addImage({bool logo = false}) async {
    final a = await pickAsset(context,
        initialKind: logo ? 'logo' : 'image', title: logo ? 'Insérer un logo' : 'Insérer une image');
    if (a == null) return;
    doc.addImage(a.id, a.aspect,
        slot: logo ? Slot.topLeft : Slot.center, width: logo ? 100 : 220, name: a.name);
  }

  Future<void> _addStamp() async {
    final a = await pickAsset(context, initialKind: 'stamp', title: 'Insérer un cachet');
    if (a == null) return;
    doc.addImage(a.id, a.aspect,
        slot: Slot.bottomRight, width: 130, front: true, name: a.name);
  }

  /// Rouvre l'atelier sur le cachet ou la signature de l'élément ; l'élément suit le nouveau dessin.
  Future<void> _editDesign(DocElement e, bool stamp) async {
    final id = e.assetId;
    if (id == null) return;
    var current = id;
    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (d) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(stamp ? 'Modifier le cachet' : 'Modifier la signature'),
            leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(d).pop()),
          ),
          body: stamp
              ? StampWorkshopPage(editAssetId: id, onSaved: (v) => current = v)
              : SignatureWorkshopPage(editAssetId: id, onSaved: (v) => current = v),
        ),
      ),
    );
    final rec = await ref.read(assetRepositoryProvider).get(current);
    if (rec == null) return;
    ref.invalidate(assetImageProvider(current));
    doc.updateElement(e.id, (x) {
      x.assetId = current;
      x.h = x.w * rec.height / rec.width;
    });
  }

  bool _isDesign(DocElement e, String kind) {
    final list = ref.watch(assetsProvider(kind)).valueOrNull ?? const <AssetRecord>[];
    return list.any((a) => a.id == e.assetId);
  }

  Future<void> _addBackground() async {
    final a = await pickAsset(context,
        initialKind: 'background', title: 'Choisir un arrière-plan');
    if (a == null) return;
    doc.addBackground(a.id, name: a.name);
  }

  Future<void> _addWatermark() async {
    final ctrl = TextEditingController(text: 'CONFIDENTIEL');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Filigrane texte'),
        content: TextField(
            controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Texte')),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Ajouter')),
        ],
      ),
    );
    final text = ctrl.text.trim();
    Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (ok == true && text.isNotEmpty) doc.addWatermark(text);
  }

  Future<void> _replaceImage(DocElement e) async {
    final a = await pickAsset(context, initialKind: e.fullPage ? 'background' : 'image');
    if (a == null) return;
    doc.updateElement(e.id, (el) {
      el.assetId = a.id;
      if (!el.fullPage) {
        el.h = el.w / (a.aspect <= 0 ? 1 : a.aspect);
      }
    });
  }

  String _title(DocElement e) {
    if (e.kind == ElementKind.watermark) return 'Filigrane : ${e.text}';
    final n = e.name.isEmpty ? 'Image' : e.name;
    return e.fullPage ? 'Arrière-plan : $n' : n;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      child: AnimatedBuilder(
        animation: doc,
        builder: (context, _) {
          final sel = doc.selected;
          final els = doc.model.elements.reversed.toList();
          return ListView(
            padding: const EdgeInsets.all(10),
            children: [
              const Text('Calques et éléments',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _action(Icons.image_outlined, 'Image', _addImage),
                _action(Icons.workspace_premium_outlined, 'Logo', () => _addImage(logo: true)),
                _action(Icons.approval_outlined, 'Cachet', _addStamp),
                _action(Icons.draw_outlined, 'Signatures', () => showSignatureInsert(context, doc)),
                _action(Icons.wallpaper_outlined, 'Arrière-plan', _addBackground),
                _action(Icons.text_fields, 'Filigrane', _addWatermark),
                _action(Icons.vertical_align_top, 'En-tête', () async {
                  final r = await showHeaderEditor(context, doc.model.header.copy(),
                      images: widget.images);
                  if (r != null) doc.setHeader(r);
                }),
                _action(Icons.vertical_align_bottom, 'Pied de page', () async {
                  final r = await showFooterEditor(context, doc.model.footer);
                  if (r != null) doc.setFooter(r);
                }),
              ]),
              const SizedBox(height: 12),
              Text(els.isEmpty ? 'Aucun élément pour le moment.' : 'Calques (du dessus au dessous)',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              for (final e in els)
                Container(
                  color: e.id == doc.selectedId ? scheme.primary.withAlpha(40) : null,
                  child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Icon(
                        e.kind == ElementKind.watermark
                            ? Icons.text_fields
                            : (e.fullPage ? Icons.wallpaper_outlined : Icons.image_outlined),
                        size: 18),
                    title: Text(_title(e), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(e.front ? 'Devant le texte' : 'Derrière le texte',
                        style: const TextStyle(fontSize: 11)),
                    trailing: IconButton(
                      tooltip: e.locked ? 'Déverrouiller' : 'Verrouiller',
                      iconSize: 18,
                      icon: Icon(e.locked ? Icons.lock : Icons.lock_open_outlined),
                      onPressed: () => doc.updateElement(e.id, (x) => x.locked = !x.locked),
                    ),
                    onTap: () => doc.select(e.id),
                  ),
                ),
              if (sel != null) ...[
                const Divider(height: 24),
                _properties(sel),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(fontSize: 12)),
        onPressed: onTap,
        icon: Icon(icon, size: 15),
        label: Text(label),
      );

  Widget _label(String t) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)));

  Widget _properties(DocElement e) {
    final setup = doc.model.setup;
    final isImage = e.kind == ElementKind.image;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Réglages : ${_title(e)}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      _label('Emplacement'),
      Wrap(spacing: 5, runSpacing: 5, children: [
        for (final s in Slot.values)
          ActionChip(
            label: Text(s.label, style: const TextStyle(fontSize: 11)),
            visualDensity: VisualDensity.compact,
            onPressed: () => doc.placeInSlot(e.id, s),
          ),
      ]),
      Text('Vous pouvez aussi faire glisser l’élément directement sur la page.',
          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      if (!e.fullPage) ...[
        _label('Taille (largeur ${(e.w * 25.4 / 72).round()} mm)'),
        Slider(
          value: e.w.clamp(20, setup.pageWidth * 1.2).toDouble(),
          min: 20,
          max: setup.pageWidth * 1.2,
          onChanged: e.locked ? null : (v) => doc.resizeElementTo(e.id, v),
        ),
      ],
      if (!e.fullPage) ...[
        _label('Rotation (${e.rotation.round()}°)'),
        Row(children: [
          IconButton(
              tooltip: 'Tourner de −90°',
              iconSize: 18,
              onPressed: e.locked ? null : () => doc.updateElement(e.id, (x) => x.rotation = _norm(x.rotation - 90)),
              icon: const Icon(Icons.rotate_left)),
          Expanded(
            child: Slider(
              value: e.rotation.clamp(-180, 180).toDouble(),
              min: -180,
              max: 180,
              onChanged: e.locked ? null : (v) => doc.updateElement(e.id, (x) => x.rotation = v),
            ),
          ),
          IconButton(
              tooltip: 'Tourner de +90°',
              iconSize: 18,
              onPressed: e.locked ? null : () => doc.updateElement(e.id, (x) => x.rotation = _norm(x.rotation + 90)),
              icon: const Icon(Icons.rotate_right)),
        ]),
      ],
      _label('Transparence (opacité ${(e.opacity * 100).round()} %)'),
      Slider(
        value: e.opacity.clamp(0.02, 1).toDouble(),
        min: 0.02,
        max: 1,
        onChanged: (v) => doc.updateElement(e.id, (x) => x.opacity = v),
      ),
      if (e.kind == ElementKind.watermark) ..._watermarkProps(e),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Devant le texte'),
        subtitle: const Text('Désactivé : derrière le texte'),
        value: e.front,
        onChanged: (v) => doc.updateElement(e.id, (x) => x.front = v),
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Verrouillé'),
        subtitle: const Text('Empêche tout déplacement accidentel'),
        value: e.locked,
        onChanged: (v) => doc.updateElement(e.id, (x) => x.locked = v),
      ),
      _label('Pages concernées'),
      Wrap(spacing: 6, children: [
        for (final s in const {
          PageScope.all: 'Toutes',
          PageScope.first: 'Première',
          PageScope.custom: 'Choisir…',
        }.entries)
          ChoiceChip(
            label: Text(s.value, style: const TextStyle(fontSize: 12)),
            selected: e.scope == s.key,
            onSelected: (_) => doc.updateElement(e.id, (x) {
              x.scope = s.key;
              if (s.key == PageScope.custom && x.pages.isEmpty) x.pages = [0];
            }),
          ),
      ]),
      if (e.scope == PageScope.custom)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _PagesField(
            key: ValueKey('pages-${e.id}'),
            initial: e.pages.map((p) => p + 1).join(', '),
            onChanged: (list) => doc.updateElement(e.id, (x) => x.pages = list),
          ),
        ),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        _action(Icons.flip_to_front, 'Avancer', () => doc.moveElementZ(e.id, 1)),
        _action(Icons.flip_to_back, 'Reculer', () => doc.moveElementZ(e.id, -1)),
        _action(Icons.copy_all_outlined, 'Dupliquer', () => doc.duplicateElement(e.id)),
        if (isImage && _isDesign(e, 'stamp'))
          _action(Icons.edit_outlined, 'Modifier le cachet', () => _editDesign(e, true)),
        if (isImage && _isDesign(e, 'signature'))
          _action(Icons.edit_outlined, 'Modifier la signature', () => _editDesign(e, false)),
        if (isImage) _action(Icons.find_replace, 'Remplacer', () => _replaceImage(e)),
        _action(Icons.delete_outline, 'Supprimer', () => doc.removeElement(e.id)),
      ]),
    ]);
  }

  double _norm(double r) {
    var v = r % 360;
    if (v > 180) v -= 360;
    if (v < -180) v += 360;
    return v;
  }

  List<Widget> _watermarkProps(DocElement e) => [
        _label('Texte'),
        _TextEditField(
          key: ValueKey('wm-${e.id}'),
          initial: e.text,
          onChanged: (v) => doc.updateElement(e.id, (x) => x.text = v.isEmpty ? ' ' : v),
        ),
        _label('Taille du texte (${e.fontSize.round()})'),
        Slider(
          value: e.fontSize.clamp(16, 200).toDouble(),
          min: 16,
          max: 200,
          onChanged: e.locked ? null : (v) => doc.updateElement(e.id, (x) => x.fontSize = v),
        ),
        _label('Couleur'),
        Wrap(spacing: 6, children: [
          for (final c in _wmColors)
            InkWell(
              onTap: () => doc.updateElement(e.id, (x) => x.colorValue = c),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Color(c),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: c == e.colorValue ? Colors.blueAccent : Colors.black26,
                      width: c == e.colorValue ? 3 : 1),
                ),
              ),
            ),
        ]),
      ];
}

class _TextEditField extends StatefulWidget {
  const _TextEditField({super.key, required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_TextEditField> createState() => _TextEditFieldState();
}

class _TextEditFieldState extends State<_TextEditField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 500), _c.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: _c, onChanged: widget.onChanged);
}

/// Saisie « 1, 3, 5 » (numéros de page à partir de 1).
class _PagesField extends StatelessWidget {
  const _PagesField({super.key, required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<List<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return _TextEditField(
      initial: initial,
      onChanged: (v) => onChanged([
        for (final s in v.split(RegExp(r'[,; ]+')))
          if (int.tryParse(s) != null && int.parse(s) >= 1) int.parse(s) - 1
      ]),
    );
  }
}
