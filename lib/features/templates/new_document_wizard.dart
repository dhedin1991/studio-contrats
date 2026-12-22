import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../core/widgets/form_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../engine/billing.dart' show montantEnLettres;
import '../../engine/design.dart';
import '../../engine/field_info.dart';
import '../../engine/model.dart';
import '../../engine/templates.dart';
import '../assets/asset_picker.dart';
import '../billing/billing_profile.dart';
import '../contacts/contact_repository.dart';
import '../contacts/contacts_page.dart';
import 'page_thumb.dart';
import 'templates_page.dart' show createDocumentFrom;

/// Assistant de création : design, en-tête de l'entreprise, puis formulaire des informations.
Future<void> showNewDocumentWizard(BuildContext context, WidgetRef ref, TemplateDef t) =>
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(child: NewDocumentWizard(template: t)),
    );

/// Document d'exemple court, pour les cartes de choix de design.
final Map<String, DocModel> _sampleCache = {};

DocModel sampleForDesign(String designId, String paletteId) =>
    _sampleCache.putIfAbsent('$designId/$paletteId', () => _buildSample(designId, paletteId));

DocModel _buildSample(String designId, String paletteId) {
  final t = templateById('pret-particuliers')!;
  final m = buildTemplate(t, designId: designId, paletteId: paletteId, now: DateTime(2026, 1, 15));
  m.blocks = m.blocks.take(8).toList();
  m.fields.addAll({'partie_1': 'Nom Prénom', 'partie_2': 'Société SARL', 'numero_contrat': '2026-001'});
  return m;
}

class NewDocumentWizard extends ConsumerStatefulWidget {
  const NewDocumentWizard({super.key, required this.template});

  final TemplateDef template;

  @override
  ConsumerState<NewDocumentWizard> createState() => _WizardState();
}

class _WizardState extends ConsumerState<NewDocumentWizard> {
  late String _design = defaultDesignFor(widget.template.category);
  String _palette = 'marine';
  late final _title = TextEditingController(text: widget.template.title);
  final _company = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _header = false;
  bool _allPages = false;
  String? _logoId;
  final Map<String, ui.Image> _images = {};
  final Map<String, TextEditingController> _fields = {};
  late final Map<String, List<FieldInfo>> _groups;
  Timer? _debounce;
  DocModel? _model;

  @override
  void initState() {
    super.initState();
    final base = buildTemplate(widget.template);
    _groups = groupFields(base.fieldKeys, widget.template.roles);
    for (final k in base.fieldKeys) {
      _fields[k] = TextEditingController(text: base.fields[k] ?? '');
    }
    for (final c in [_title, _company, _address, _phone, _email, ..._fields.values]) {
      c.addListener(_later);
    }
    _rebuild();
    _prefillNumber();
  }

  String _autoWords = '';

  /// Numéro de contrat proposé automatiquement (CT-2027-001, puis 002…).
  Future<void> _prefillNumber() async {
    final c = _fields['numero_contrat'];
    if (c == null) return;
    final n = await BillingStore(ref.read(databaseProvider)).nextNumber('CT');
    if (mounted && (c.text.trim().isEmpty || c.text.trim() == '2026-001')) c.text = n;
  }

  /// Écrit le montant en lettres tant que vous ne l'avez pas modifié vous-même.
  void _syncWords() {
    final w = _fields['montant_en_lettres'], m = _fields['montant'];
    if (w == null || m == null) return;
    final auto = montantEnLettres(m.text) ?? '';
    if (w.text.trim().isEmpty || w.text == _autoWords) {
      _autoWords = auto;
      if (w.text != auto) w.text = auto;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final all = [_title, _company, _address, _phone, _email, ..._fields.values];
    Future.delayed(const Duration(milliseconds: 500), () {
      for (final c in all) {
        c.dispose();
      }
    });
    super.dispose();
  }

  void _later() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(_rebuild);
    });
  }

  void _rebuild() {
    _syncWords();
    final withHeader = _header && (_company.text.trim().isNotEmpty || _logoId != null);
    final m = buildTemplate(widget.template, designId: _design, paletteId: _palette, withHeader: withHeader);
    for (final e in _fields.entries) {
      final v = e.value.text.trim();
      if (v.isNotEmpty) m.fields[e.key] = v;
    }
    if (withHeader) {
      m.header
        ..enabled = true
        ..company = _company.text.trim()
        ..address = _address.text.trim()
        ..phone = _phone.text.trim()
        ..email = _email.text.trim()
        ..logoAssetId = _logoId
        ..firstPageOnly = !_allPages
        ..template = const {'prestige', 'elegance', 'classique', 'notarial'}.contains(_design) ? 1 : 0;
    }
    _model = m;
  }

  Future<void> _pickLogo() async {
    final a = await pickAsset(context, initialKind: 'logo', title: 'Choisir le logo de l’en-tête');
    if (a == null) return;
    final img = await ref.read(assetImageProvider(a.id).future);
    if (!mounted) return;
    setState(() {
      _logoId = a.id;
      if (img != null) _images[a.id] = img;
      _header = true;
      _rebuild();
    });
  }

  Future<void> _create() async {
    final m = _model!;
    final title = _title.text.trim().isEmpty ? widget.template.title : _title.text.trim();
    final number = m.fields['numero_contrat'];
    if (number != null) await BillingStore(ref.read(databaseProvider)).consumeNumber('CT', number);
    if (!mounted) return;
    Navigator.of(context).pop();
    await createDocumentFrom(ref,
        title: title, category: documentCategoryFor(widget.template), content: m.toJsonString());
  }

  Widget _designPicker() {
    final scheme = Theme.of(context).colorScheme;
    final ids = [kNoDesign, ...kDesigns.map((d) => d.id)];
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: ids.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final id = ids[i];
          final d = designById(id);
          final selected = id == _design;
          return GestureDetector(
            onTap: () => setState(() {
              _design = id;
              _rebuild();
            }),
            child: Container(
              width: 104,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2.5 : 1),
              ),
              child: Column(children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: PageThumb(model: sampleForDesign(id, _palette), width: 200),
                  ),
                ),
                const SizedBox(height: 4),
                Text(d?.name ?? 'Sans design', style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _palettePicker() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in kPalettes)
          Tooltip(
            message: p.name,
            child: GestureDetector(
              onTap: () => setState(() {
                _palette = p.id;
                _rebuild();
              }),
              child: Container(
                width: 44,
                height: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _palette == p.id ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2.5),
                ),
                padding: const EdgeInsets.all(2),
                child: Row(children: [
                  Expanded(flex: 3, child: ColoredBox(color: Color(p.primary), child: const SizedBox.expand())),
                  Expanded(flex: 2, child: ColoredBox(color: Color(p.accent), child: const SizedBox.expand())),
                ]),
              ),
            ),
          ),
      ]);

  Widget _field(TextEditingController c, String label,
          {String hint = '', bool multi = false, TextInputType? kb, IconData? icon, bool date = false}) =>
      LabeledField(controller: c, label: label, hint: hint.isEmpty ? null : hint, multi: multi, keyboard: kb, icon: icon, date: date, onChanged: (_) => _later());

  Widget _form() {
    final scheme = Theme.of(context).colorScheme;
    final all = _fields.values.toList();
    final filled = all.where((c) => c.text.trim().isNotEmpty).length;
    final cards = <Widget>[
      FormCard(
        title: '1. Nom du document',
        icon: Icons.title,
        children: [_field(_title, 'Titre dans votre bibliothèque', icon: Icons.title)],
      ),
      FormCard(
        title: '2. Design de la page',
        icon: Icons.palette_outlined,
        help: 'Touchez un design pour l’appliquer. Vous pourrez le changer plus tard depuis l’éditeur.',
        children: [_designPicker(), const SizedBox(height: 10), _palettePicker()],
      ),
      FormCard(
        title: '3. En-tête de mon entreprise',
        icon: Icons.badge_outlined,
        help: 'Facultatif. L’en-tête s’affiche en haut du document, sous le décor du design.',
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ajouter mon en-tête (logo, nom, adresse, contacts)'),
            value: _header,
            onChanged: (v) => setState(() {
              _header = v;
              _rebuild();
            }),
          ),
          if (_header) ...[
            _field(_company, 'Nom de l’entreprise', icon: Icons.business_outlined),
            _field(_address, 'Adresse', multi: true, icon: Icons.place_outlined),
            _field(_phone, 'Téléphone', kb: TextInputType.phone, icon: Icons.phone_outlined),
            _field(_email, 'E-mail', kb: TextInputType.emailAddress, icon: Icons.mail_outline),
            Row(children: [
              OutlinedButton.icon(
                  onPressed: _pickLogo,
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: Text(_logoId == null ? 'Choisir mon logo' : 'Changer le logo')),
              if (_logoId != null)
                IconButton(
                    tooltip: 'Retirer le logo',
                    onPressed: () => setState(() {
                          _logoId = null;
                          _rebuild();
                        }),
                    icon: const Icon(Icons.close)),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Répéter l’en-tête sur toutes les pages'),
              subtitle: const Text('Sinon : première page seulement'),
              value: _allPages,
              onChanged: (v) => setState(() {
                _allPages = v;
                _rebuild();
              }),
            ),
          ],
        ],
      ),
      for (final g in _groups.entries)
        FormCard(
          title: g.key,
          icon: Icons.edit_note_outlined,
          filled: g.value.where((f) => (_fields[f.key]?.text.trim() ?? '').isNotEmpty).length,
          total: g.value.length,
          children: [
            ..._contactButtons(g.value),
            TwoColumns(breakpoint: 520, gap: 14, children: [
              for (final f in g.value)
                _field(_fields[f.key]!, f.label,
                    hint: f.hint,
                    multi: f.multiline,
                    kb: f.number ? TextInputType.number : null,
                    icon: iconForField(f.key),
                    date: f.key.startsWith('date')),
            ]),
          ],
        ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (all.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: filled / all.length, minHeight: 8, backgroundColor: scheme.surfaceContainerHighest),
                ),
              ),
              const SizedBox(width: 10),
              Text('$filled / ${all.length} informations remplies', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        Text('Remplissez ce que vous savez : tout ce qui reste vide apparaîtra entre {{accolades}} pour être complété plus tard.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        TwoColumns(breakpoint: 860, children: cards),
        Text(kTemplateDisclaimer, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 80),
      ],
    );
  }

  void _set(String key, String v) {
    final c = _fields[key];
    if (c != null && v.trim().isNotEmpty) c.text = v.trim();
  }

  /// Boutons « Choisir dans mes contacts » pour chaque partie du contrat.
  List<Widget> _contactButtons(List<FieldInfo> fields) {
    final out = <Widget>[];
    for (final f in fields) {
      final m = RegExp(r'^partie_(\d+)$').firstMatch(f.key);
      if (m != null) {
        final n = m.group(1)!;
        final role = f.label.split(' — ').first;
        out.add(Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: () async {
                final c = await pickContact(context, ref, title: 'Choisir : $role');
                if (c == null) return;
                setState(() {
                  _set('partie_$n', c.displayName);
                  _set('adresse_partie_$n', c.address);
                  _set('id_partie_$n', c.identification);
                  _set('contact_partie_$n', [c.phone, c.email].where((s) => s.isNotEmpty).join(' / '));
                });
              },
              icon: const Icon(Icons.contacts_outlined, size: 18),
              label: Text('$role : choisir dans mes contacts'),
            ),
          ),
        ));
      } else if (f.key == 'nom_client') {
        out.add(Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: () async {
                final c = await pickContact(context, ref, title: 'Choisir le destinataire');
                if (c == null) return;
                setState(() {
                  _set('nom_client', c.displayName);
                  _set('adresse_client', c.address);
                  _set('email_client', c.email);
                  _set('telephone_client', c.phone);
                });
              },
              icon: const Icon(Icons.contacts_outlined, size: 18),
              label: const Text('Destinataire : choisir dans mes contacts'),
            ),
          ),
        ));
      }
    }
    return out;
  }

  Widget _preview(double width) {
    final m = _model!;
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.topCenter,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(child: PageThumb(model: m, width: width, images: _images)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template.title, overflow: TextOverflow.ellipsis),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
                onPressed: _create, icon: const Icon(Icons.check, size: 18), label: const Text('Créer le document')),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 820) {
          return Row(children: [
            Expanded(child: _form()),
            SizedBox(width: 400, child: _preview(360)),
          ]);
        }
        return Column(children: [
          Expanded(child: _form()),
          Material(
            elevation: 6,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('Voir l’aperçu de la page'),
              onTap: () => showDialog<void>(
                context: context,
                builder: (d) => Dialog(
                  child: SizedBox(height: c.maxHeight * 0.9, child: _preview(c.maxWidth * 0.78)),
                ),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}
