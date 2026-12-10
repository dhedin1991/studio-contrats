import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../engine/signature.dart';
import '../../engine/signature_presets.dart';
import '../assets/asset_import.dart';
import '../assets/asset_repository.dart';
import 'signature_painter.dart';

const kInkColors = <int>[0xFF14283F, 0xFF000000, 0xFF1F3A93, 0xFF0B5FD6, 0xFF6A1B9A, 0xFF0E7C3A];

String todayFr() {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(n.day)}/${two(n.month)}/${n.year}';
}

/// Atelier de signatures : tracé manuscrit ou image importée, nom, fonction, date.
/// Une signature créée ici est une signature VISUELLE (image) : elle n'a pas de valeur de
/// vérification ni de traçabilité comme une signature électronique certifiée.
class SignatureWorkshopPage extends ConsumerStatefulWidget {
  const SignatureWorkshopPage({super.key, this.editAssetId, this.onSaved});

  /// Ouvre directement ce cachet/cette signature pour le modifier (depuis un document).
  final String? editAssetId;

  /// Appelé après chaque enregistrement, avec l'identifiant du dessin enregistré.
  final ValueChanged<String>? onSaved;

  @override
  ConsumerState<SignatureWorkshopPage> createState() => _SignatureWorkshopPageState();
}

class _SignatureWorkshopPageState extends ConsumerState<SignatureWorkshopPage> {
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

  SignatureSpec _spec = SignatureSpec(date: todayFr());
  String? _editId;
  ui.Image? _img;
  bool _authorized = false;
  int _formKey = 0;
  final _title = TextEditingController(text: 'Ma signature');
  final _name = TextEditingController();
  final _role = TextEditingController();
  final _date = TextEditingController(text: todayFr());
  double _padWidth = 400;

  @override
  void dispose() {
    _title.dispose();
    _name.dispose();
    _role.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    final id = _spec.imageAssetId;
    if (id == null) {
      setState(() => _img = null);
      return;
    }
    final img = await ref.read(assetImageProvider(id).future);
    if (mounted) setState(() => _img = img);
  }

  void _syncFields() {
    _name.text = _spec.name;
    _role.text = _spec.role;
    _date.text = _spec.date;
  }

  Offset _local(Offset p) {
    final s = SignatureSpec.areaW / _padWidth;
    return Offset((p.dx * s).clamp(0, SignatureSpec.areaW), (p.dy * s).clamp(0, SignatureSpec.areaH));
  }

  void _down(PointerDownEvent e) {
    if (e.localPosition.dy * SignatureSpec.areaW / _padWidth > SignatureSpec.areaH + 2) return;
    setState(() => _spec.strokes.add([_local(e.localPosition)]));
    _drawing = true;
  }

  bool _drawing = false;

  void _move(PointerMoveEvent e) {
    if (!_drawing || _spec.strokes.isEmpty) return;
    setState(() => _spec.strokes.last.add(_local(e.localPosition)));
  }

  Future<void> _importImage() async {
    try {
      final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
          withData: true);
      final f = res?.files.firstOrNull;
      if (f == null) return;
      final bytes = f.bytes ?? (f.path == null ? null : await File(f.path!).readAsBytes());
      if (bytes == null) return;
      final rec = await importImageBytes(ref.read(assetRepositoryProvider),
          kind: 'sigsrc', name: f.name, bytes: bytes);
      setState(() {
        _spec.imageAssetId = rec.id;
        _spec.strokes.clear();
      });
      await _loadImage();
    } on FormatException catch (e) {
      if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _open(AssetRecord a) async {
    final json = await ref.read(assetRepositoryProvider).loadSpec(a.id);
    if (json == null) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Cette image importée n’est pas modifiable ; créez un bloc à partir de celle-ci.')));
      }
      return;
    }
    setState(() {
      _spec = SignatureSpec.decode(json);
      _editId = a.id;
      _title.text = a.name;
      _authorized = true;
      _formKey++;
      _syncFields();
    });
    await _loadImage();
  }

  void _new() {
    setState(() {
      _spec = SignatureSpec(date: todayFr());
      _editId = null;
      _img = null;
      _authorized = false;
      _title.text = 'Ma signature';
      _formKey++;
      _syncFields();
    });
  }

  Future<void> _save({bool asCopy = false}) async {
    if (!_spec.hasInk) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Dessinez ou importez d’abord une signature.')));
      return;
    }
    if (!_authorized) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('Cochez l’autorisation : seule une signature qui est la vôtre ou dont vous disposez de l’accord peut être enregistrée.')));
      return;
    }
    final repo = ref.read(assetRepositoryProvider);
    final r = await renderSignaturePng(_spec, image: _img);
    final json = _spec.encode();
    if (_editId != null && !asCopy) {
      await repo.updateDesign(_editId!,
          name: _title.text, bytes: r.bytes, width: r.width, height: r.height, spec: json);
      ref.invalidate(assetImageProvider(_editId!));
      ref.invalidate(assetBytesProvider(_editId!));
    } else {
      final rec = await repo.add(
          kind: 'signature',
          name: asCopy ? '${_title.text} (copie)' : _title.text,
          bytes: r.bytes,
          width: r.width,
          height: r.height,
          mime: 'image/png',
          spec: json);
      _editId = rec.id;
      if (asCopy) _title.text = rec.name;
    }
    ref.read(assetsRevisionProvider.notifier).state++;
    if (_editId != null) widget.onSaved?.call(_editId!);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Signature enregistrée dans votre bibliothèque.')));
    }
  }

  Future<void> _delete(AssetRecord a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer cette signature ?'),
        content: Text('« ${a.name} » sera supprimée de la bibliothèque.'),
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

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> on, {String Function(double)? fmt}) =>
      Row(children: [
        SizedBox(width: 100, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: (x) => setState(() => on(x)))),
        SizedBox(width: 44, child: Text(fmt?.call(v) ?? v.toStringAsFixed(0), textAlign: TextAlign.end, style: const TextStyle(fontSize: 11))),
      ]);

  Widget _pad(ColorScheme scheme) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth.clamp(200.0, 640.0).toDouble();
      _padWidth = w;
      final h = w * _spec.totalHeight / SignatureSpec.areaW;
      return Center(
        child: Container(
          key: const Key('signature-pad'),
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: Colors.white, border: Border.all(color: scheme.outline), borderRadius: BorderRadius.circular(6)),
          child: Listener(
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: (_) => _drawing = false,
            onPointerCancel: (_) => _drawing = false,
            child: CustomPaint(painter: SignaturePainter(_spec, image: _img), size: Size(w, h)),
          ),
        ),
      );
    });
  }

  Widget _controls(ColorScheme scheme) {
    return ListView(
      key: ValueKey(_formKey),
      children: [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Nom dans la bibliothèque', isDense: true)),
        const SizedBox(height: 10),
        const Text('Modèles de présentation', style: TextStyle(fontWeight: FontWeight.w600)),
        const Text('Mention, cadre et ligne : votre tracé et votre nom sont conservés.', style: TextStyle(fontSize: 11)),
        const SizedBox(height: 6),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kSignaturePresets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final p = kSignaturePresets[i];
              final sample = SignatureSpec(name: 'Nom Prénom', role: 'Fonction', colorValue: _spec.colorValue);
              p.applyTo(sample);
              final selected = _spec.header == p.header &&
                  _spec.frame == p.frame &&
                  _spec.showLine == p.showLine &&
                  _spec.dotted == p.dotted;
              return InkWell(
                key: ValueKey('sigpreset-${p.id}'),
                onTap: () => setState(() => p.applyTo(_spec)),
                child: Container(
                  width: 112,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
                      borderRadius: BorderRadius.circular(6)),
                  child: Column(children: [
                    Expanded(
                        child: Center(
                            child: AspectRatio(
                                aspectRatio: SignatureSpec.areaW / sample.totalHeight,
                                child: CustomPaint(painter: SignaturePainter(sample))))),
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
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          OutlinedButton.icon(
              onPressed: _spec.strokes.isEmpty ? null : () => setState(() => _spec.strokes.removeLast()),
              icon: const Icon(Icons.undo, size: 16),
              label: const Text('Annuler le trait')),
          OutlinedButton.icon(
              onPressed: () => setState(() {
                    _spec.strokes.clear();
                    _spec.imageAssetId = null;
                    _img = null;
                  }),
              icon: const Icon(Icons.clear, size: 16),
              label: const Text('Effacer')),
          OutlinedButton.icon(
              onPressed: _importImage,
              icon: const Icon(Icons.image_outlined, size: 16),
              label: const Text('Importer une image')),
        ]),
        const SizedBox(height: 8),
        const Text('Couleur de l’encre', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final c in kInkColors)
            InkWell(
              onTap: () => setState(() => _spec.colorValue = c),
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
        _slider('Épaisseur du trait', _spec.thickness, 1, 8, (v) => _spec.thickness = v),
        _slider('Transparence', _spec.opacity, 0.2, 1, (v) => _spec.opacity = v, fmt: (v) => '${(v * 100).round()} %'),
        const Divider(),
        TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nom du signataire', isDense: true),
            onChanged: (v) => setState(() => _spec.name = v)),
        const SizedBox(height: 8),
        TextField(
            controller: _role,
            decoration: const InputDecoration(labelText: 'Fonction', isDense: true),
            onChanged: (v) => setState(() => _spec.role = v)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: _date,
                  decoration: const InputDecoration(labelText: 'Date', isDense: true),
                  onChanged: (v) => setState(() => _spec.date = v))),
          TextButton(
              onPressed: () => setState(() {
                    _date.text = todayFr();
                    _spec.date = _date.text;
                  }),
              child: const Text('Aujourd’hui')),
        ]),
        SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Ligne de signature', style: TextStyle(fontSize: 13)),
            value: _spec.showLine,
            onChanged: (v) => setState(() => _spec.showLine = v)),
        CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Cette signature est la mienne, ou j’ai l’autorisation de la signataire de l’utiliser.',
                style: TextStyle(fontSize: 12)),
            value: _authorized,
            onChanged: (v) => setState(() => _authorized = v ?? false)),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(6)),
          child: Text(
              'Signature visuelle : c’est une image insérée dans le document. Elle ne constitue pas une signature électronique avec vérification d’identité et traçabilité.',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        ),
      ],
    );
  }

  Widget _library(ColorScheme scheme, {required bool horizontal}) {
    final list = ref.watch(assetsProvider('signature'));
    return list.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Erreur : $e'),
      data: (items) {
        if (items.isEmpty) {
          return Text('Aucune signature enregistrée.', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant));
        }
        Widget tile(AssetRecord a) => InkWell(
              onTap: () => _open(a),
              child: Container(
                width: horizontal ? 110 : null,
                margin: const EdgeInsets.only(bottom: 8, right: 8),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(width: _editId == a.id ? 2 : 1, color: _editId == a.id ? scheme.primary : scheme.outline),
                    borderRadius: BorderRadius.circular(6)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: 60, child: AssetThumb(id: a.id, cacheWidth: 240)),
                  Row(children: [
                    Expanded(child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.black87))),
                    InkWell(onTap: () => _delete(a), child: const Icon(Icons.delete_outline, size: 16, color: Colors.black54)),
                  ]),
                ]),
              ),
            );
        return horizontal
            ? SizedBox(height: 108, child: ListView(scrollDirection: Axis.horizontal, children: [for (final a in items) tile(a)]))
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
      if (_editId != null) OutlinedButton(onPressed: () => _save(asCopy: true), child: const Text('Enregistrer une copie')),
      OutlinedButton(onPressed: _new, child: const Text('Nouvelle')),
    ]);
    final head = const Text('Atelier de signatures', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 860) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            head,
            const SizedBox(height: 10),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                    width: 170,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Ma bibliothèque', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Expanded(child: _library(scheme, horizontal: false)),
                    ])),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  actions,
                  const SizedBox(height: 10),
                  const Text('Dessinez avec le doigt, le stylet ou la souris :', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 6),
                  Expanded(child: SingleChildScrollView(child: _pad(scheme))),
                ])),
                const SizedBox(width: 12),
                SizedBox(width: 340, child: _controls(scheme)),
              ]),
            ),
          ]);
        }
        return ListView(children: [
          head,
          const SizedBox(height: 8),
          _library(scheme, horizontal: true),
          const SizedBox(height: 6),
          _pad(scheme),
          const SizedBox(height: 8),
          actions,
          const SizedBox(height: 8),
          SizedBox(height: 760, child: _controls(scheme)),
        ]);
      }),
    );
  }
}
