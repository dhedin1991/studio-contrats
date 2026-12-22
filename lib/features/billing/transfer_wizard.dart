import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import '../../engine/billing.dart';
import '../../engine/design.dart';
import '../../engine/model.dart';
import '../templates/page_thumb.dart';
import '../templates/templates_page.dart' show createDocumentFrom;
import '../contacts/contacts_page.dart';
import 'billing_profile.dart';
import 'logo_card.dart';
import 'invoice_wizard.dart' show todayFr;

class _BenCtl {
  _BenCtl()
      : name = TextEditingController(),
        bank = TextEditingController(),
        account = TextEditingController(),
        bic = TextEditingController(),
        amount = TextEditingController(),
        reason = TextEditingController();
  final TextEditingController name, bank, account, bic, amount, reason;
  List<TextEditingController> get all => [name, bank, account, bic, amount, reason];
}

/// Création guidée d'un ordre de virement bancaire (simple, permanent, international, groupé).
class TransferWizard extends ConsumerStatefulWidget {
  const TransferWizard({super.key, required this.kind});

  final TransferKind kind;

  @override
  ConsumerState<TransferWizard> createState() => _TransferWizardState();
}

class _TransferWizardState extends ConsumerState<TransferWizard> {
  late final TransferKind kind = widget.kind;
  String _layout = 'standard';
  String _palette = 'marine';
  String _currency = 'EUR';
  String _fees = 'SHA';
  String _frequency = 'Mensuelle';
  BillingProfile _profile = BillingProfile();
  bool _loaded = false;
  bool _saveProfile = true;

  final _number = TextEditingController();
  final _date = TextEditingController(text: todayFr());
  final _place = TextEditingController();
  final _exec = TextEditingController();
  final _end = TextEditingController();
  final _country = TextEditingController();
  final _instructions = TextEditingController();
  final _oName = TextEditingController(), _oAddr = TextEditingController(), _oPhone = TextEditingController();
  final _dBank = TextEditingController(), _dAgency = TextEditingController(), _dHolder = TextEditingController(), _dNumber = TextEditingController(), _dRib = TextEditingController(), _dIban = TextEditingController(), _dBic = TextEditingController();
  final List<_BenCtl> _bens = [_BenCtl()];
  Timer? _debounce;
  String? _logoId;
  final Map<String, ui.Image> _images = {};
  DocModel? _model;

  List<TextEditingController> get _all => [_number, _date, _place, _exec, _end, _country, _instructions, _oName, _oAddr, _oPhone, _dBank, _dAgency, _dHolder, _dNumber, _dRib, _dIban, _dBic];

  @override
  void initState() {
    super.initState();
    for (final c in _all) {
      c.addListener(_later);
    }
    for (final b in _bens) {
      for (final c in b.all) {
        c.addListener(_later);
      }
    }
    _init();
  }

  Future<void> _init() async {
    final store = BillingStore(ref.read(databaseProvider));
    final p = await store.load();
    ui.Image? logoImg;
    if (p.logoAssetId != null) logoImg = await ref.read(assetImageProvider(p.logoAssetId!).future);
    final n = await store.nextNumber('VIR');
    if (!mounted) return;
    setState(() {
      _profile = p;
      _logoId = p.logoAssetId;
      if (logoImg != null) _images[p.logoAssetId!] = logoImg;
      _currency = p.currency;
      _oName.text = p.issuer.name;
      _oAddr.text = p.issuer.address;
      _oPhone.text = p.issuer.phone;
      _number.text = n;
      if (p.banks.isNotEmpty) _useBank(p.banks.first);
      _loaded = true;
      _rebuild();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final all = [..._all, for (final b in _bens) ...b.all];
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

  void _useBank(BankAccount b) {
    _dBank.text = b.bank;
    _dAgency.text = b.agency;
    _dHolder.text = b.holder;
    _dNumber.text = b.accountNumber;
    _dRib.text = b.rib;
    _dIban.text = b.iban;
    _dBic.text = b.bic;
  }

  BankAccount _debit() => BankAccount(
      bank: _dBank.text.trim(),
      agency: _dAgency.text.trim(),
      holder: _dHolder.text.trim(),
      accountNumber: _dNumber.text.trim(),
      rib: _dRib.text.trim(),
      iban: _dIban.text.trim(),
      bic: _dBic.text.trim());

  TransferData _data() => TransferData(
        kind: kind,
        number: _number.text.trim(),
        date: _date.text.trim(),
        place: _place.text.trim(),
        executionDate: _exec.text.trim(),
        orderer: BillParty(name: _oName.text.trim(), address: _oAddr.text.trim(), phone: _oPhone.text.trim()),
        debit: _debit(),
        beneficiaries: [
          for (final b in (kind == TransferKind.groupe ? _bens : _bens.take(1)))
            Beneficiary(
                name: b.name.text.trim(),
                bank: b.bank.text.trim(),
                account: b.account.text.trim(),
                bic: b.bic.text.trim(),
                amount: parseAmount(b.amount.text),
                reason: b.reason.text.trim())
        ],
        currency: _currency,
        fees: _fees,
        frequency: _frequency,
        endDate: _end.text.trim(),
        bankName: _dBank.text.trim(),
        instructions: _instructions.text.trim(),
        country: _country.text.trim(),
      );

  void _rebuild() {
    _model = buildTransferOrder(_data(), layoutId: _layout, paletteId: _palette);
    attachBillingLogo(_model!, _logoId);
  }

  Future<void> _create() async {
    final data = _data();
    final first = data.beneficiaries.isEmpty ? '' : data.beneficiaries.first.name;
    final title = '${kind.label} ${data.number}${first.isEmpty ? '' : ' — $first'}'.trim();
    final store = BillingStore(ref.read(databaseProvider));
    if (_saveProfile) {
      _profile
        ..issuer = BillParty(name: data.orderer.name, address: data.orderer.address, phone: data.orderer.phone, email: _profile.issuer.email, taxId: _profile.issuer.taxId)
        ..currency = _currency;
      final b = data.debit;
      if (!b.isEmpty && !_profile.banks.any((x) => x.iban == b.iban && x.accountNumber == b.accountNumber && x.rib == b.rib)) {
        _profile.banks.insert(0, b);
      }
      _profile.logoAssetId = _logoId;
      await store.save(_profile);
    }
    await store.consumeNumber('VIR', data.number);
    if (!mounted) return;
    final fm = _model ?? buildTransferOrder(data, layoutId: _layout, paletteId: _palette);
    attachBillingLogo(fm, _logoId);
    final content = fm.toJsonString();
    Navigator.of(context).pop();
    await createDocumentFrom(ref, title: title, category: 'virement', content: content);
  }

  Widget _f(TextEditingController c, String label, {String? hint, bool multi = false, IconData? icon, bool date = false, TextInputType? kb, String? help}) =>
      LabeledField(controller: c, label: label, hint: hint, multi: multi, icon: icon, date: date, keyboard: kb, help: help, onChanged: (_) => _later());

  Widget _layoutPicker() {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final l in kTransferLayouts)
        InkWell(
          onTap: () => setState(() {
            _layout = l.id;
            _palette = l.paletteId;
            _rebuild();
          }),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 190,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _layout == l.id ? scheme.primary : scheme.outlineVariant, width: _layout == l.id ? 2.5 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(l.description, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
            ]),
          ),
        ),
    ]);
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

  Widget _benForm(int i) {
    final b = _bens[i];
    final intl = kind == TransferKind.international;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (kind == TransferKind.groupe)
        Row(children: [
          Text('Bénéficiaire ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          const Spacer(),
          IconButton(
            tooltip: 'Supprimer ce bénéficiaire',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: _bens.length <= 1
                ? null
                : () => setState(() {
                      final r = _bens.removeAt(i);
                      Future.delayed(const Duration(milliseconds: 500), () {
                        for (final c in r.all) {
                          c.dispose();
                        }
                      });
                      _rebuild();
                    }),
          ),
        ]),
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton.icon(
            onPressed: () async {
              final c = await pickContact(context, ref, title: 'Choisir le bénéficiaire');
              if (c == null) return;
              setState(() {
                b.name.text = c.displayName;
                if (c.bank.isNotEmpty) b.bank.text = c.bank;
                if (c.iban.isNotEmpty) b.account.text = c.iban;
                if (c.bic.isNotEmpty) b.bic.text = c.bic;
              });
            },
            icon: const Icon(Icons.contacts_outlined, size: 18),
            label: const Text('Choisir dans mes contacts'),
          ),
        ),
      ),
      TwoColumns(breakpoint: 520, gap: 14, children: [
        _f(b.name, 'Nom du bénéficiaire', icon: Icons.person_outline),
        _f(b.bank, 'Banque du bénéficiaire', icon: Icons.account_balance_outlined),
        _f(b.account, intl ? 'IBAN du bénéficiaire' : 'Numéro de compte ou RIB', icon: Icons.tag),
        if (intl) _f(b.bic, 'BIC / SWIFT', icon: Icons.tag),
        _f(b.amount, 'Montant', icon: Icons.payments_outlined, kb: TextInputType.number),
        _f(b.reason, 'Motif', icon: Icons.description_outlined),
      ]),
      if (kind == TransferKind.groupe) const Divider(height: 24),
    ]);
  }

  Widget _form() {
    final scheme = Theme.of(context).colorScheme;
    final d = _data();
    final cards = <Widget>[
      FormCard(
        title: 'Modèle de l’ordre',
        icon: Icons.palette_outlined,
        children: [_layoutPicker(), const SizedBox(height: 10), _palettePicker()],
      ),
      BillingLogoCard(
        assetId: _logoId,
        image: _logoId == null ? null : _images[_logoId],
        onChanged: (id, img) => setState(() {
          _logoId = id;
          if (id != null && img != null) _images[id] = img;
          _rebuild();
        }),
      ),
      FormCard(
        title: 'Donneur d’ordre',
        icon: Icons.person_outline,
        help: 'Saisi une seule fois : conservé pour vos prochains ordres.',
        children: [
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_oName, 'Nom ou raison sociale', icon: Icons.person_outline),
            _f(_oAddr, 'Adresse', icon: Icons.place_outlined, multi: true),
            _f(_oPhone, 'Téléphone', icon: Icons.phone_outlined, kb: TextInputType.phone),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Retenir ces informations pour la prochaine fois'),
            value: _saveProfile,
            onChanged: (v) => setState(() => _saveProfile = v),
          ),
        ],
      ),
      FormCard(
        title: 'Compte à débiter',
        icon: Icons.account_balance_outlined,
        children: [
          if (_profile.banks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final b in _profile.banks)
                  InputChip(
                    avatar: const Icon(Icons.account_balance, size: 16),
                    label: Text(b.bank.isEmpty ? 'Compte' : '${b.bank}${b.accountNumber.isEmpty ? '' : ' — ${b.accountNumber}'}', style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() {
                      _useBank(b);
                      _rebuild();
                    }),
                    onDeleted: () => setState(() {
                      _profile.banks.remove(b);
                      BillingStore(ref.read(databaseProvider)).save(_profile);
                    }),
                    deleteButtonTooltipMessage: 'Oublier ce compte',
                  ),
              ]),
            ),
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_dBank, 'Banque', icon: Icons.account_balance_outlined),
            _f(_dAgency, 'Agence', icon: Icons.store_outlined),
            _f(_dHolder, 'Titulaire du compte', icon: Icons.person_outline),
            _f(_dNumber, 'Numéro de compte', icon: Icons.tag),
            _f(_dRib, 'RIB', icon: Icons.tag, hint: 'Code banque, guichet, compte, clé'),
            if (kind == TransferKind.international) _f(_dIban, 'IBAN', icon: Icons.tag),
            if (kind == TransferKind.international) _f(_dBic, 'BIC / SWIFT', icon: Icons.tag),
          ]),
        ],
      ),
      FormCard(
        title: kind == TransferKind.groupe ? 'Bénéficiaires' : 'Bénéficiaire',
        icon: Icons.people_outline,
        children: [
          for (var i = 0; i < (kind == TransferKind.groupe ? _bens.length : 1); i++) _benForm(i),
          if (kind == TransferKind.groupe)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  final b = _BenCtl();
                  for (final c in b.all) {
                    c.addListener(_later);
                  }
                  _bens.add(b);
                }),
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un bénéficiaire'),
              ),
            ),
          if (kind == TransferKind.groupe && d.total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Total : ${formatMoney(d.total, d.cur)} — ${moneyInWords(d.total, d.cur)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            ),
        ],
      ),
      FormCard(
        title: 'Conditions du virement',
        icon: Icons.event_outlined,
        children: [
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_number, 'Référence de l’ordre', icon: Icons.tag, help: 'Numérotation automatique, modifiable.'),
            _f(_date, 'Date', icon: Icons.calendar_today_outlined, date: true),
            _f(_exec, 'Date d’exécution souhaitée', icon: Icons.event_outlined, date: true),
            _f(_place, 'Fait à (ville)', icon: Icons.place_outlined),
            if (kind == TransferKind.permanent) _f(_end, 'Date de fin (vide = jusqu’à révocation)', icon: Icons.event_busy_outlined, date: true),
            if (kind == TransferKind.international) _f(_country, 'Pays de destination', icon: Icons.public),
          ]),
          Row(children: [
            const Text('Devise :  '),
            DropdownButton<String>(
              value: _currency,
              onChanged: (v) => setState(() {
                _currency = v ?? 'EUR';
                _rebuild();
              }),
              items: [for (final c in kCurrencies) DropdownMenuItem(value: c.code, child: Text('${c.symbol} — ${c.plural}', style: const TextStyle(fontSize: 12.5)))],
            ),
          ]),
          if (kind == TransferKind.permanent)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final f in ['Hebdomadaire', 'Mensuelle', 'Trimestrielle', 'Semestrielle', 'Annuelle'])
                  ChoiceChip(
                      label: Text(f, style: const TextStyle(fontSize: 12)),
                      selected: _frequency == f,
                      onSelected: (_) => setState(() {
                            _frequency = f;
                            _rebuild();
                          })),
              ]),
            ),
          if (kind == TransferKind.international)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final f in [('SHA', 'Frais partagés (SHA)'), ('OUR', 'À ma charge (OUR)'), ('BEN', 'Au bénéficiaire (BEN)')])
                  ChoiceChip(
                      label: Text(f.$2, style: const TextStyle(fontSize: 12)),
                      selected: _fees == f.$1,
                      onSelected: (_) => setState(() {
                            _fees = f.$1;
                            _rebuild();
                          })),
              ]),
            ),
          const SizedBox(height: 8),
          _f(_instructions, 'Instructions particulières (facultatif)', multi: true, icon: Icons.notes_outlined),
        ],
      ),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      TwoColumns(breakpoint: 860, children: cards),
      Text('Document à présenter à votre banque : vérifiez le format exigé par votre établissement.', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
      const SizedBox(height: 80),
    ]);
  }

  Widget _preview(double width) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(child: _model == null ? const SizedBox.shrink() : PageThumb(model: _model!, width: width, images: _images)),
      );

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return Scaffold(appBar: AppBar(title: Text(kind.label)), body: const Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(
        title: Text('Ordre de virement — ${kind.label}', overflow: TextOverflow.ellipsis),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(onPressed: _create, icon: const Icon(Icons.check, size: 18), label: const Text('Créer le document')),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 900) {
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
                builder: (d) => Dialog(child: SizedBox(height: c.maxHeight * 0.9, child: _preview(c.maxWidth * 0.78))),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}
