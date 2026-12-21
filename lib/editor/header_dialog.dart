import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../engine/elements.dart';
import '../engine/model.dart';
import '../features/assets/asset_picker.dart';
import '../features/assets/asset_repository.dart' show HeaderPreset;
import 'decor.dart';

const kHeaderColors = <int>[
  0xFF14283F, 0xFF1F5FD6, 0xFF1E8449, 0xFFC0392B, 0xFF7D3C98, 0xFFA8842C, 0xFF000000, 0xFF555555,
];

/// Aperçu en direct d'un en-tête, dessiné par le même code que la page.
class HeaderPreview extends StatelessWidget {
  const HeaderPreview({super.key, required this.config, this.images = const {}, this.width = 340});

  final HeaderConfig config;
  final Map<String, ui.Image> images;
  final double width;

  @override
  Widget build(BuildContext context) {
    final setup = PageSetup();
    final scale = width / setup.pageWidth;
    final h = (config.height + HeaderConfig.top + 10) * scale;
    final shown = config.copy()..enabled = true;
    return Container(
      width: width,
      height: h.clamp(30, 400).toDouble(),
      decoration: BoxDecoration(
          color: Colors.white, border: Border.all(color: Colors.black26)),
      child: ClipRect(
        child: CustomPaint(
          painter: _HeaderPainter(shown, images, setup, scale),
        ),
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  _HeaderPainter(this.config, this.images, this.setup, this.scale);

  final HeaderConfig config;
  final Map<String, ui.Image> images;
  final PageSetup setup;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    paintHeader(canvas, setup,
        PageDecor(elements: const [], header: config, footer: FooterConfig(), images: images), 0);
  }

  @override
  bool shouldRepaint(covariant _HeaderPainter old) => true;
}

Widget _colorRow(int current, void Function(int) pick) => Wrap(spacing: 6, children: [
      for (final c in kHeaderColors)
        InkWell(
          onTap: () => pick(c),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Color(c),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                  color: c == current ? Colors.blueAccent : Colors.black26,
                  width: c == current ? 3 : 1),
            ),
          ),
        ),
    ]);

/// Éditeur d'en-tête : modèle, coordonnées, logo, couleurs, première page ou toutes.
/// Retourne la nouvelle configuration, ou null si annulé.
Future<HeaderConfig?> showHeaderEditor(BuildContext context, HeaderConfig initial,
    {Map<String, ui.Image> images = const {}, bool showEnableSwitch = true}) {
  return showDialog<HeaderConfig>(
    context: context,
    builder: (_) => _HeaderEditor(initial: initial.copy(), images: images, showEnable: showEnableSwitch),
  );
}

class _HeaderEditor extends ConsumerStatefulWidget {
  const _HeaderEditor({required this.initial, required this.images, required this.showEnable});

  final HeaderConfig initial;
  final Map<String, ui.Image> images;
  final bool showEnable;

  @override
  ConsumerState<_HeaderEditor> createState() => _HeaderEditorState();
}

class _HeaderEditorState extends ConsumerState<_HeaderEditor> {
  late final HeaderConfig c = widget.initial;
  late final _company = TextEditingController(text: c.company);
  late final _address = TextEditingController(text: c.address);
  late final _phone = TextEditingController(text: c.phone);
  late final _email = TextEditingController(text: c.email);
  late final _refs = TextEditingController(text: c.refs);
  final Map<String, ui.Image> _extra = {};

  @override
  void initState() {
    super.initState();
    if (c.logoAssetId != null) _loadLogo(c.logoAssetId!);
  }

  Future<void> _loadLogo(String id) async {
    final img = await ref.read(assetImageProvider(id).future);
    if (img != null && mounted) setState(() => _extra[id] = img);
  }

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 500), () {
      for (final t in [_company, _address, _phone, _email, _refs]) {
        t.dispose();
      }
    });
    super.dispose();
  }

  void _sync() {
    c
      ..company = _company.text
      ..address = _address.text
      ..phone = _phone.text
      ..email = _email.text
      ..refs = _refs.text;
  }

  Widget _field(TextEditingController t, String label, {int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: t,
          maxLines: lines,
          onChanged: (_) => setState(_sync),
          decoration: InputDecoration(labelText: label),
        ),
      );

  Future<void> _savePreset() async {
    _sync();
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Enregistrer cet en-tête'),
        content: TextField(
            controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nom')),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Enregistrer')),
        ],
      ),
    );
    final name = ctrl.text;
    Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (ok != true) return;
    final json = c.toJson()..['en'] = true;
    await ref.read(assetRepositoryProvider).saveHeaderPreset(name, _encode(json));
    ref.read(assetsRevisionProvider.notifier).state++;
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('En-tête enregistré dans « Mes en-têtes ».')));
    }
  }

  void _applyPreset(HeaderPreset p) {
    final loaded = HeaderConfig.fromJson(_decode(p.json));
    setState(() {
      c
        ..template = loaded.template
        ..company = loaded.company
        ..address = loaded.address
        ..phone = loaded.phone
        ..email = loaded.email
        ..refs = loaded.refs
        ..logoAssetId = loaded.logoAssetId
        ..logoSize = loaded.logoSize
        ..colorValue = loaded.colorValue
        ..fontSize = loaded.fontSize
        ..showRule = loaded.showRule
        ..firstPageOnly = loaded.firstPageOnly;
      _company.text = c.company;
      _address.text = c.address;
      _phone.text = c.phone;
      _email.text = c.email;
      _refs.text = c.refs;
    });
    if (c.logoAssetId != null) _loadLogo(c.logoAssetId!);
  }

  @override
  Widget build(BuildContext context) {
    final presets = ref.watch(headerPresetsProvider).valueOrNull ?? const <HeaderPreset>[];
    final imgs = {...widget.images, ..._extra};
    return AlertDialog(
      title: const Text('En-tête du document'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (widget.showEnable)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Afficher l’en-tête'),
                value: c.enabled,
                onChanged: (v) => setState(() => c.enabled = v),
              ),
            Center(child: HeaderPreview(config: c, images: imgs)),
            const SizedBox(height: 10),
            if (presets.isNotEmpty) ...[
              const Text('Mes en-têtes enregistrés'),
              Wrap(spacing: 6, children: [
                for (final p in presets)
                  ActionChip(label: Text(p.name), onPressed: () => _applyPreset(p)),
              ]),
              const SizedBox(height: 10),
            ],
            const Text('Modèle'),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [
              for (var i = 0; i < HeaderConfig.templateNames.length; i++)
                ChoiceChip(
                  label: Text(HeaderConfig.templateNames[i]),
                  selected: c.template == i,
                  onSelected: (_) => setState(() => c.template = i),
                ),
            ]),
            const SizedBox(height: 10),
            _field(_company, 'Nom de l’entreprise'),
            _field(_address, 'Adresse'),
            _field(_phone, 'Téléphone'),
            _field(_email, 'E-mail'),
            _field(_refs, 'Références professionnelles (SIRET, n° de TVA…)'),
            Row(children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final a = await pickAsset(context, initialKind: 'logo', title: 'Choisir un logo');
                  if (a != null) {
                    setState(() => c.logoAssetId = a.id);
                    _loadLogo(a.id);
                  }
                },
                icon: const Icon(Icons.image_outlined, size: 16),
                label: Text(c.logoAssetId == null ? 'Ajouter un logo' : 'Changer le logo'),
              ),
              if (c.logoAssetId != null)
                TextButton(
                    onPressed: () => setState(() => c.logoAssetId = null),
                    child: const Text('Retirer')),
            ]),
            if (c.logoAssetId != null) ...[
              const Text('Taille du logo'),
              Slider(
                  value: c.logoSize.clamp(20, 120).toDouble(),
                  min: 20,
                  max: 120,
                  onChanged: (v) => setState(() => c.logoSize = v)),
            ],
            const Text('Couleur'),
            const SizedBox(height: 4),
            _colorRow(c.colorValue, (v) => setState(() => c.colorValue = v)),
            const SizedBox(height: 8),
            const Text('Taille du texte'),
            Slider(
                value: c.fontSize.clamp(7, 16).toDouble(),
                min: 7,
                max: 16,
                divisions: 9,
                label: c.fontSize.toStringAsFixed(0),
                onChanged: (v) => setState(() => c.fontSize = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Trait de séparation'),
              value: c.showRule,
              onChanged: (v) => setState(() => c.showRule = v),
            ),
            const Text('Pages concernées'),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [
              ChoiceChip(
                  label: const Text('Toutes les pages'),
                  selected: !c.firstPageOnly,
                  onSelected: (_) => setState(() => c.firstPageOnly = false)),
              ChoiceChip(
                  label: const Text('Première page seulement'),
                  selected: c.firstPageOnly,
                  onSelected: (_) => setState(() => c.firstPageOnly = true)),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        OutlinedButton(onPressed: _savePreset, child: const Text('Enregistrer le modèle')),
        FilledButton(
            onPressed: () {
              _sync();
              if (widget.showEnable == false) c.enabled = true;
              Navigator.of(context).pop(c);
            },
            child: const Text('Appliquer')),
      ],
    );
  }
}

String _encode(Map<String, Object?> m) => jsonEncode(m);
Map<String, Object?> _decode(String s) => (jsonDecode(s) as Map).cast<String, Object?>();


Future<FooterConfig?> showFooterEditor(BuildContext context, FooterConfig initial) {
  return showDialog<FooterConfig>(context: context, builder: (_) => _FooterEditor(initial: initial.copy()));
}

class _FooterEditor extends StatefulWidget {
  const _FooterEditor({required this.initial});

  final FooterConfig initial;

  @override
  State<_FooterEditor> createState() => _FooterEditorState();
}

class _FooterEditorState extends State<_FooterEditor> {
  late final FooterConfig c = widget.initial;
  late final _text = TextEditingController(text: c.text);

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 500), _text.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pied de page'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Afficher le pied de page'),
              value: c.enabled,
              onChanged: (v) => setState(() => c.enabled = v),
            ),
            TextField(
              controller: _text,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Texte (une ligne par ligne)',
                  hintText: 'Nom de l’entreprise · Adresse · Téléphone'),
            ),
            const SizedBox(height: 10),
            const Text('Alignement'),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [
              for (final e in const {0: 'Gauche', 1: 'Centre', 2: 'Droite'}.entries)
                ChoiceChip(
                    label: Text(e.value),
                    selected: c.align == e.key,
                    onSelected: (_) => setState(() => c.align = e.key)),
            ]),
            const SizedBox(height: 10),
            const Text('Couleur'),
            const SizedBox(height: 4),
            _colorRow(c.colorValue, (v) => setState(() => c.colorValue = v)),
            const SizedBox(height: 8),
            const Text('Taille du texte'),
            Slider(
                value: c.fontSize.clamp(7, 14).toDouble(),
                min: 7,
                max: 14,
                divisions: 7,
                label: c.fontSize.toStringAsFixed(0),
                onChanged: (v) => setState(() => c.fontSize = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Trait de séparation'),
              value: c.showRule,
              onChanged: (v) => setState(() => c.showRule = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Afficher sur la première page'),
              value: c.firstPage,
              onChanged: (v) => setState(() => c.firstPage = v),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(
            onPressed: () {
              c.text = _text.text;
              Navigator.of(context).pop(c);
            },
            child: const Text('Appliquer')),
      ],
    );
  }
}
