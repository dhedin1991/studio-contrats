import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../engine/stamp.dart';
import '../../engine/stamp_presets.dart';
import '../assets/asset_import.dart';
import '../assets/asset_picker.dart';
import '../assets/asset_repository.dart';
import 'stamp_painter.dart';

const kStampColors = <int>[
  0xFF1F3A93, 0xFF0B5FD6, 0xFF0E7C3A, 0xFFB3261E, 0xFF6A1B9A, 0xFF000000, 0xFF444444, 0xFF8A5A00,
];

/// Atelier de cachets : conception, aperçu instantané, bibliothèque modifiable.
class StampWorkshopPage extends ConsumerStatefulWidget {
  const StampWorkshopPage({super.key, this.editAssetId, this.onSaved});

  /// Ouvre directement ce cachet/cette signature pour le modifier (depuis un document).
  final String? editAssetId;

  /// Appelé après chaque enregistrement, avec l'identifiant du dessin enregistré.
  final ValueChanged<String>? onSaved;

  @override
  ConsumerState<StampWorkshopPage> createState() => _StampWorkshopPageState();
}

class _StampWorkshopPageState extends ConsumerState<StampWorkshopPage> {
  @override
  void initState() {
    super.initState();
    final id = widget.editAssetId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final a = await ref.read(assetRepositoryProvider).get(id);
        if (a != null && mounted) await _open(a);
      });
    }
  }

  StampSpec _spec = StampSpec.starter();
  String? _editId;
  final _name = TextEditingController(text: 'Mon cachet');
  ui.Image? _logo;
  int _formKey = 0; // force la reconstruction des champs texte au chargement d'un cachet

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _change(VoidCallback f) => setState(f);

  Future<void> _loadLogo() async {
    final id = _spec.logoAssetId;
    if (id == null) {
      setState(() => _logo = null);
      return;
    }
    final img = await ref.read(assetImageProvider(id).future);
    if (mounted) setState(() => _logo = img);
  }

  Future<void> _pickLogo() async {
    final a = await pickAsset(context, initialKind: 'logo', title: 'Logo du cachet');
    if (a == null) return;
    _spec.logoAssetId = a.id;
    await _loadLogo();
  }

  Future<void> _open(AssetRecord a) async {
    final json = await ref.read(assetRepositoryProvider).loadSpec(a.id);
    if (json == null) return;
    setState(() {
      _spec = StampSpec.decode(json);
      _editId = a.id;
      _name.text = a.name;
      _formKey++;
    });
    await _loadLogo();
  }

  /// Applique un modèle : forme, couleurs et textes d'exemple (le logo choisi est conservé).
  void _applyPreset(StampPreset p) {
    final keepLogo = _spec.logoAssetId;
    final s = p.build();
    s.logoAssetId = keepLogo;
    setState(() {
      _spec = s;
      _formKey++;
    });
  }

  void _new() {
    setState(() {
      _spec = StampSpec.starter();
      _editId = null;
      _name.text = 'Mon cachet';
      _logo = null;
      _formKey++;
    });
  }

  Future<void> _save({bool asCopy = false}) async {
    final repo = ref.read(assetRepositoryProvider);
    final r = await renderStampPng(_spec, logo: _logo);
    final json = _spec.encode();
    if (_editId != null && !asCopy) {
      await repo.updateDesign(_editId!,
          name: _name.text, bytes: r.bytes, width: r.width, height: r.height, spec: json);
      ref.invalidate(assetImageProvider(_editId!));
      ref.invalidate(assetBytesProvider(_editId!));
    } else {
      final rec = await repo.add(
          kind: 'stamp',
          name: asCopy ? '${_name.text} (copie)' : _name.text,
          bytes: r.bytes,
          width: r.width,
          height: r.height,
          mime: 'image/png',
          spec: json);
      _editId = rec.id;
      if (asCopy) _name.text = rec.name;
    }
    ref.read(assetsRevisionProvider.notifier).state++;
    if (_editId != null) widget.onSaved?.call(_editId!);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Cachet enregistré dans votre bibliothèque.')));
    }
  }

  Future<void> _delete(AssetRecord a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer ce cachet ?'),
        content: Text('« ${a.name} » sera supprimé. Les documents qui l’utilisent afficheront un cadre vide.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(assetRepositoryProvider).delete(a.id);
    ref.read(assetsRevisionProvider.notifier).state++;
    if (_editId == a.id) _new();
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> on,
      {String Function(double)? fmt}) {
    return Row(children: [
      SizedBox(width: 112, child: Text(label, style: const TextStyle(fontSize: 12))),
      Expanded(
          child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: (x) => _change(() => on(x)))),
      SizedBox(
          width: 44,
          child: Text(fmt?.call(v) ?? v.toStringAsFixed(0),
              textAlign: TextAlign.end, style: const TextStyle(fontSize: 11))),
    ]);
  }

  Widget _preview(ColorScheme scheme) {
    final box = _spec.boxSize;
    return Container(
      decoration: BoxDecoration(
          color: Colors.white, border: Border.all(color: scheme.outline), borderRadius: BorderRadius.circular(6)),
      padding: const EdgeInsets.all(18),
      child: Center(
        child: AspectRatio(
          aspectRatio: box.w / box.h,
          child: CustomPaint(painter: StampPainter(_spec, logo: _logo)),
        ),
      ),
    );
  }

  Widget _controls(ColorScheme scheme) {
    return ListView(
      key: ValueKey(_formKey),
      padding: const EdgeInsets.only(right: 4),
      children: [
        TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nom du cachet', isDense: true)),
        const SizedBox(height: 10),
        const Text('Modèles de cachet', style: TextStyle(fontWeight: FontWeight.w600)),
        const Text('Touchez un modèle, puis remplacez les textes par les vôtres.',
            style: TextStyle(fontSize: 11)),
        const SizedBox(height: 6),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kStampPresets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final p = kStampPresets[i];
              final s = p.build();
              final box = s.boxSize;
              return InkWell(
                key: ValueKey('preset-${p.id}'),
                onTap: () => _applyPreset(p),
                child: Container(
                  width: 92,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(6)),
                  child: Column(children: [
                    Expanded(
                        child: Center(
                            child: AspectRatio(
                                aspectRatio: box.w / box.h, child: CustomPaint(painter: StampPainter(s))))),
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: Colors.black87)),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        const Text('Forme', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 6, children: [
          for (final s in StampShape.values)
            ChoiceChip(
                label: Text(s.label, style: const TextStyle(fontSize: 12)),
                selected: _spec.shape == s,
                onSelected: (_) => _change(() {
                      _spec.shape = s;
                      _spec.aspect = null;
                    })),
        ]),
        if (_spec.shape != StampShape.circle && _spec.shape != StampShape.square)
          _slider('Proportions', _spec.ratio, 0.6, 2.8, (v) => _spec.aspect = v,
              fmt: (v) => v.toStringAsFixed(1)),
        const SizedBox(height: 6),
        const Text('Couleur', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final c in kStampColors)
            InkWell(
              onTap: () => _change(() => _spec.colorValue = c),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                        width: _spec.colorValue == c ? 3 : 1,
                        color: _spec.colorValue == c ? scheme.primary : scheme.outline)),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        _slider('Épaisseur', _spec.border, 1, 10, (v) => _spec.border = v),
        _slider('Transparence', _spec.opacity, 0.2, 1, (v) => _spec.opacity = v,
            fmt: (v) => '${(v * 100).round()} %'),
        _slider('Orientation', _spec.rotation, -180, 180, (v) => _spec.rotation = v,
            fmt: (v) => '${v.round()}°'),
        SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Double contour', style: TextStyle(fontSize: 13)),
            value: _spec.doubleBorder,
            onChanged: (v) => _change(() => _spec.doubleBorder = v)),
        SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Fond légèrement teinté', style: TextStyle(fontSize: 13)),
            value: _spec.fill,
            onChanged: (v) => _change(() => _spec.fill = v)),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Logo', style: TextStyle(fontWeight: FontWeight.w600))),
          if (_spec.logoAssetId != null)
            TextButton(
                onPressed: () {
                  _spec.logoAssetId = null;
                  _loadLogo();
                },
                child: const Text('Retirer')),
          OutlinedButton(
              onPressed: _pickLogo,
              child: Text(_spec.logoAssetId == null ? 'Ajouter un logo' : 'Changer')),
        ]),
        if (_spec.logoAssetId != null)
          _slider('Taille du logo', _spec.logoScale, 0.1, 0.8, (v) => _spec.logoScale = v,
              fmt: (v) => '${(v * 100).round()} %'),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Textes', style: TextStyle(fontWeight: FontWeight.w600))),
          FilledButton.tonalIcon(
              onPressed: () => _change(() => _spec.texts.add(StampText(text: 'NOUVEAU TEXTE'))),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Ajouter un texte')),
        ]),
        for (final t in _spec.texts)
          _TextCard(
            key: ObjectKey(t),
            text: t,
            slider: _slider,
            onChanged: () => _change(() {}),
            onDelete: () => _change(() => _spec.texts.remove(t)),
          ),
      ],
    );
  }

  Widget _library(ColorScheme scheme, {required bool horizontal}) {
    final list = ref.watch(assetsProvider('stamp'));
    return list.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Erreur : $e'),
      data: (items) {
        Widget tile(AssetRecord a) => InkWell(
              onTap: () => _open(a),
              child: Container(
                width: horizontal ? 96 : null,
                margin: const EdgeInsets.only(bottom: 8, right: 8),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                        width: _editId == a.id ? 2 : 1,
                        color: _editId == a.id ? scheme.primary : scheme.outline),
                    borderRadius: BorderRadius.circular(6)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: 70, child: AssetThumb(id: a.id, cacheWidth: 200)),
                  Row(children: [
                    Expanded(
                        child: Text(a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Colors.black87))),
                    InkWell(
                        onTap: () => _delete(a),
                        child: const Icon(Icons.delete_outline, size: 16, color: Colors.black54)),
                  ]),
                ]),
              ),
            );
        if (items.isEmpty) {
          return Text('Aucun cachet enregistré.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant));
        }
        return horizontal
            ? SizedBox(
                height: 112,
                child: ListView(scrollDirection: Axis.horizontal, children: [for (final a in items) tile(a)]))
            : ListView(children: [for (final a in items) tile(a)]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final actions = Wrap(spacing: 8, runSpacing: 6, children: [
      FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_outlined, size: 18),
          label: Text(_editId == null ? 'Enregistrer' : 'Mettre à jour')),
      if (_editId != null)
        OutlinedButton(onPressed: () => _save(asCopy: true), child: const Text('Enregistrer une copie')),
      OutlinedButton(onPressed: _new, child: const Text('Nouveau')),
    ]);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 860;
        final head = Row(children: [
          const Expanded(
              child: Text('Atelier de cachets',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
        ]);
        if (wide) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            head,
            const SizedBox(height: 10),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                    width: 150,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Ma bibliothèque', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Expanded(child: _library(scheme, horizontal: false)),
                    ])),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(children: [
                  Align(alignment: Alignment.centerLeft, child: actions),
                  const SizedBox(height: 10),
                  Expanded(child: _preview(scheme)),
                ])),
                const SizedBox(width: 12),
                SizedBox(width: 380, child: _controls(scheme)),
              ]),
            ),
          ]);
        }
        return ListView(children: [
          head,
          const SizedBox(height: 8),
          _library(scheme, horizontal: true),
          SizedBox(height: 260, child: _preview(scheme)),
          const SizedBox(height: 8),
          actions,
          const SizedBox(height: 8),
          SizedBox(height: 900, child: _controls(scheme)),
        ]);
      }),
    );
  }
}

class _TextCard extends StatefulWidget {
  const _TextCard(
      {super.key, required this.text, required this.slider, required this.onChanged, required this.onDelete});

  final StampText text;
  final Widget Function(String, double, double, double, ValueChanged<double>, {String Function(double)? fmt})
      slider;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  State<_TextCard> createState() => _TextCardState();
}

class _TextCardState extends State<_TextCard> {
  late final TextEditingController _c = TextEditingController(text: widget.text.text);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.text;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(children: [
          Row(children: [
            Expanded(
                child: TextField(
                    controller: _c,
                    decoration: const InputDecoration(isDense: true, labelText: 'Texte'),
                    onChanged: (v) {
                      t.text = v;
                      widget.onChanged();
                    })),
            IconButton(tooltip: 'Supprimer ce texte', onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline)),
          ]),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 6, children: [
              for (final m in TextMode.values)
                ChoiceChip(
                    label: Text(m.label, style: const TextStyle(fontSize: 12)),
                    selected: t.mode == m,
                    onSelected: (_) {
                      t.mode = m;
                      widget.onChanged();
                    }),
              FilterChip(
                  label: const Text('Gras', style: TextStyle(fontSize: 12)),
                  selected: t.bold,
                  onSelected: (v) {
                    t.bold = v;
                    widget.onChanged();
                  }),
            ]),
          ),
          widget.slider('Taille', t.size, 8, 40, (v) => t.size = v),
          widget.slider('Espacement', t.spacing, 0, 12, (v) => t.spacing = v),
          widget.slider(t.mode == TextMode.straight ? 'Position (haut/bas)' : 'Distance du bord', t.dy, -70, 70,
              (v) => t.dy = v),
          if (t.mode == TextMode.straight)
            widget.slider('Inclinaison', t.rotation, -45, 45, (v) => t.rotation = v,
                fmt: (v) => '${v.round()}°'),
        ]),
      ),
    );
  }
}
