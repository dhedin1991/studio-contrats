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

String todayFr() => formatDateFr(DateTime.now());

class _LineCtl {
  _LineCtl({String ref = '', String label = '', String qty = '1', String price = '', String vat = '20'})
      : ref = TextEditingController(text: ref),
        label = TextEditingController(text: label),
        qty = TextEditingController(text: qty),
        price = TextEditingController(text: price),
        vat = TextEditingController(text: vat);

  final TextEditingController ref, label, qty, price, vat;

  List<TextEditingController> get all => [ref, label, qty, price, vat];
}

/// Création guidée d'une facture, d'un avoir, d'une proforma, d'une facture de livraison ou d'un bon de livraison.
class InvoiceWizard extends ConsumerStatefulWidget {
  const InvoiceWizard({super.key, required this.kind});

  final BillKind kind;

  @override
  ConsumerState<InvoiceWizard> createState() => _InvoiceWizardState();
}

class _InvoiceWizardState extends ConsumerState<InvoiceWizard> {
  late final BillKind kind = widget.kind;
  String _layout = 'classique';
  String _palette = 'marine';
  String _currency = 'EUR';
  bool _withVat = true;
  BillingProfile _profile = BillingProfile();
  bool _loaded = false;

  final _number = TextEditingController();
  final _date = TextEditingController(text: todayFr());
  final _due = TextEditingController();
  final _reference = TextEditingController();
  final _payMode = TextEditingController(text: 'Virement bancaire');
  final _place = TextEditingController();
  final _related = TextEditingController();
  final _deposit = TextEditingController(text: '30');
  final _discount = TextEditingController(text: '0');
  final _delivAddress = TextEditingController();
  final _carrier = TextEditingController();
  final _delivDate = TextEditingController();
  final _notes = TextEditingController();
  final _iName = TextEditingController(), _iAddr = TextEditingController(), _iPhone = TextEditingController(), _iMail = TextEditingController(), _iTax = TextEditingController();
  final _cName = TextEditingController(), _cAddr = TextEditingController(), _cPhone = TextEditingController(), _cMail = TextEditingController(), _cTax = TextEditingController();
  final _bBank = TextEditingController(), _bHolder = TextEditingController(), _bAgency = TextEditingController(), _bNumber = TextEditingController(), _bRib = TextEditingController(), _bIban = TextEditingController(), _bBic = TextEditingController();
  final List<_LineCtl> _lines = [_LineCtl(), _LineCtl()];
  bool _saveProfile = true;
  Timer? _debounce;
  String? _logoId;
  final Map<String, ui.Image> _images = {};
  DocModel? _model;

  List<TextEditingController> get _all => [
        _number, _date, _due, _reference, _payMode, _place, _related, _deposit, _discount, _delivAddress, _carrier, _delivDate, _notes,
        _iName, _iAddr, _iPhone, _iMail, _iTax, _cName, _cAddr, _cPhone, _cMail, _cTax,
        _bBank, _bHolder, _bAgency, _bNumber, _bRib, _bIban, _bBic,
      ];

  @override
  void initState() {
    super.initState();
    for (final c in _all) {
      c.addListener(_later);
    }
    for (final l in _lines) {
      for (final c in l.all) {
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
    final n = await store.nextNumber(kind.prefix);
    if (!mounted) return;
    setState(() {
      _profile = p;
      _logoId = p.logoAssetId;
      if (logoImg != null) _images[p.logoAssetId!] = logoImg;
      _currency = p.currency;
      _withVat = kind.hasPrices && p.withVat;
      _iName.text = p.issuer.name;
      _iAddr.text = p.issuer.address;
      _iPhone.text = p.issuer.phone;
      _iMail.text = p.issuer.email;
      _iTax.text = p.issuer.taxId;
      _number.text = n;
      for (final l in _lines) {
        l.vat.text = p.vat == p.vat.roundToDouble() ? p.vat.toStringAsFixed(0) : p.vat.toString();
      }
      if (p.banks.isNotEmpty) _useBank(p.banks.first);
      _loaded = true;
      _rebuild();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final all = [..._all, for (final l in _lines) ...l.all];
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
    _bBank.text = b.bank;
    _bHolder.text = b.holder;
    _bAgency.text = b.agency;
    _bNumber.text = b.accountNumber;
    _bRib.text = b.rib;
    _bIban.text = b.iban;
    _bBic.text = b.bic;
  }

  BankAccount _bank() => BankAccount(
      bank: _bBank.text.trim(),
      holder: _bHolder.text.trim(),
      agency: _bAgency.text.trim(),
      accountNumber: _bNumber.text.trim(),
      rib: _bRib.text.trim(),
      iban: _bIban.text.trim(),
      bic: _bBic.text.trim());

  InvoiceData _data() => InvoiceData(
        kind: kind,
        number: _number.text.trim(),
        date: _date.text.trim(),
        dueDate: _due.text.trim(),
        reference: _reference.text.trim(),
        issuer: BillParty(name: _iName.text.trim(), address: _iAddr.text.trim(), phone: _iPhone.text.trim(), email: _iMail.text.trim(), taxId: _iTax.text.trim()),
        client: BillParty(name: _cName.text.trim(), address: _cAddr.text.trim(), phone: _cPhone.text.trim(), email: _cMail.text.trim(), taxId: _cTax.text.trim()),
        lines: [
          for (final l in _lines)
            if (l.label.text.trim().isNotEmpty || parseAmount(l.price.text) != 0)
              BillLine(
                  ref: l.ref.text.trim(),
                  label: l.label.text.trim(),
                  qty: parseAmount(l.qty.text) == 0 ? 1 : parseAmount(l.qty.text),
                  unitPrice: parseAmount(l.price.text),
                  vat: parseAmount(l.vat.text))
        ],
        currency: _currency,
        withVat: _withVat,
        discountPercent: parseAmount(_discount.text),
        depositPercent: parseAmount(_deposit.text),
        paymentMode: _payMode.text.trim(),
        bank: _bank(),
        notes: _notes.text,
        deliveryAddress: _delivAddress.text.trim(),
        carrier: _carrier.text.trim(),
        deliveryDate: _delivDate.text.trim(),
        relatedInvoice: _related.text.trim(),
        place: _place.text.trim(),
      );

  void _rebuild() {
    _model = buildInvoice(_data(), layoutId: _layout, paletteId: _palette);
    attachBillingLogo(_model!, _logoId);
  }

  Future<void> _create() async {
    final data = _data();
    final title = '${kind.label} ${data.number.isEmpty ? '' : data.number}${data.client.name.isEmpty ? '' : ' — ${data.client.name}'}'.trim();
    final store = BillingStore(ref.read(databaseProvider));
    if (_saveProfile) {
      _profile
        ..issuer = data.issuer
        ..currency = _currency
        ..withVat = _withVat;
      final lineVat = _lines.map((l) => parseAmount(l.vat.text)).where((v) => v > 0);
      if (lineVat.isNotEmpty) _profile.vat = lineVat.first;
      final b = data.bank;
      if (b != null && !b.isEmpty && !_profile.banks.any((x) => x.iban == b.iban && x.accountNumber == b.accountNumber && x.rib == b.rib)) {
        _profile.banks.insert(0, b);
      }
      _profile.logoAssetId = _logoId;
      await store.save(_profile);
    }
    await store.consumeNumber(kind.prefix, data.number);
    if (!mounted) return;
    final fm = _model ?? buildInvoice(data, layoutId: _layout, paletteId: _palette);
    attachBillingLogo(fm, _logoId);
    final content = fm.toJsonString();
    Navigator.of(context).pop();
    await createDocumentFrom(ref, title: title, category: 'facture', content: content);
  }

  // --- éléments d'interface -------------------------------------------------

  Widget _f(TextEditingController c, String label, {String? hint, bool multi = false, IconData? icon, bool date = false, TextInputType? kb, String? help}) =>
      LabeledField(controller: c, label: label, hint: hint, multi: multi, icon: icon, date: date, keyboard: kb, help: help, onChanged: (_) => _later());

  Widget _layoutPicker() {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final l in kBillLayouts)
        InkWell(
          onTap: () => setState(() {
            _layout = l.id;
            _palette = l.paletteId;
            _rebuild();
          }),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 168,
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

  Widget _lineRow(int i) {
    final l = _lines[i];
    Widget cell(TextEditingController c, String label, {int flex = 1, TextInputType? kb}) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: LabeledField(controller: c, label: label, keyboard: kb, onChanged: (_) => _later()),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!kind.hasPrices) cell(l.ref, 'Réf.', flex: 2),
        cell(l.label, 'Désignation', flex: 6),
        cell(l.qty, 'Qté', flex: 2, kb: TextInputType.number),
        if (kind.hasPrices) cell(l.price, 'Prix unitaire', flex: 3, kb: TextInputType.number),
        if (kind.hasPrices && _withVat) cell(l.vat, 'TVA %', flex: 2, kb: TextInputType.number),
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: IconButton(
            tooltip: 'Supprimer cette ligne',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: _lines.length <= 1
                ? null
                : () => setState(() {
                      final removed = _lines.removeAt(i);
                      Future.delayed(const Duration(milliseconds: 500), () {
                        for (final c in removed.all) {
                          c.dispose();
                        }
                      });
                      _rebuild();
                    }),
          ),
        ),
      ]),
    );
  }

  Widget _totals() {
    final d = _data();
    final cur = d.cur;
    final scheme = Theme.of(context).colorScheme;
    Widget row(String a, String b, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: bold ? 14 : 12.5)),
            Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 14 : 12.5)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        row('Total HT', formatMoney(d.subtotal, cur)),
        if (d.discountPercent > 0) row('Remise', formatMoney(-d.discount, cur)),
        if (_withVat) row('TVA', formatMoney(d.vatAmount, cur)),
        const Divider(height: 14),
        row(_withVat ? 'Total TTC' : 'Total', formatMoney(d.totalTtc, cur), bold: true),
        if (kind == BillKind.acompte) row('Acompte demandé', formatMoney(d.deposit, cur), bold: true),
        if (d.totalTtc > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text(moneyInWords(d.amountDue.abs(), cur), style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: scheme.onSurfaceVariant))),
          ),
      ]),
    );
  }

  Widget _banksCard() {
    return FormCard(
      title: 'Coordonnées bancaires',
      icon: Icons.account_balance_outlined,
      help: 'Facultatif. Elles s’impriment sous la facture pour le règlement par virement.',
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
          _f(_bBank, 'Banque', icon: Icons.account_balance_outlined),
          _f(_bHolder, 'Titulaire du compte', icon: Icons.person_outline),
          _f(_bAgency, 'Agence', icon: Icons.store_outlined),
          _f(_bNumber, 'Numéro de compte', icon: Icons.tag),
          _f(_bRib, 'RIB', icon: Icons.tag, hint: 'Code banque, guichet, compte, clé'),
          _f(_bIban, 'IBAN', icon: Icons.tag),
          _f(_bBic, 'BIC / SWIFT', icon: Icons.tag),
        ]),
      ],
    );
  }

  Widget _form() {
    final scheme = Theme.of(context).colorScheme;
    final cards = <Widget>[
      FormCard(
        title: 'Modèle de ${kind.label.toLowerCase()}',
        icon: Icons.palette_outlined,
        help: 'Choisissez la présentation et les couleurs. Vous pourrez encore changer le design depuis l’éditeur.',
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
        title: 'Mes coordonnées (émetteur)',
        icon: Icons.business_outlined,
        help: 'Saisies une seule fois : elles sont gardées pour vos prochains documents.',
        children: [
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_iName, 'Nom ou raison sociale', icon: Icons.business_outlined),
            _f(_iAddr, 'Adresse', icon: Icons.place_outlined, multi: true),
            _f(_iPhone, 'Téléphone', icon: Icons.phone_outlined, kb: TextInputType.phone),
            _f(_iMail, 'E-mail', icon: Icons.mail_outline, kb: TextInputType.emailAddress),
            _f(_iTax, 'N° d’identification (SIRET, n° de TVA…)', icon: Icons.tag),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Retenir ces coordonnées pour la prochaine fois'),
            value: _saveProfile,
            onChanged: (v) => setState(() => _saveProfile = v),
          ),
        ],
      ),
      FormCard(
        title: kind == BillKind.bonLivraison ? 'Destinataire' : 'Client',
        icon: Icons.person_outline,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final c = await pickContact(context, ref, title: 'Choisir un client');
                  if (c == null) return;
                  setState(() {
                    _cName.text = c.displayName;
                    _cAddr.text = c.address;
                    _cPhone.text = c.phone;
                    _cMail.text = c.email;
                    _cTax.text = c.identification;
                  });
                },
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: const Text('Choisir dans mes contacts'),
              ),
            ),
          ),
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_cName, 'Nom ou raison sociale', icon: Icons.person_outline),
            _f(_cAddr, 'Adresse', icon: Icons.place_outlined, multi: true),
            _f(_cPhone, 'Téléphone', icon: Icons.phone_outlined, kb: TextInputType.phone),
            _f(_cMail, 'E-mail', icon: Icons.mail_outline, kb: TextInputType.emailAddress),
            _f(_cTax, 'N° d’identification du client', icon: Icons.tag),
          ]),
        ],
      ),
      FormCard(
        title: 'Informations du document',
        icon: Icons.description_outlined,
        children: [
          TwoColumns(breakpoint: 520, gap: 14, children: [
            _f(_number, 'Numéro', icon: Icons.tag, help: 'Numérotation automatique, modifiable.'),
            _f(_date, 'Date', icon: Icons.calendar_today_outlined, date: true),
            if (kind.hasPrices) _f(_due, kind == BillKind.proforma ? 'Valable jusqu’au' : 'Date d’échéance', icon: Icons.event_outlined, date: true),
            _f(_reference, 'Référence (commande, contrat…)', icon: Icons.tag),
            if (kind.hasPrices) _f(_payMode, 'Mode de règlement', icon: Icons.payments_outlined),
            _f(_place, 'Fait à (ville)', icon: Icons.place_outlined),
            if (kind == BillKind.avoir) _f(_related, 'Facture concernée (numéro)', icon: Icons.tag),
            if (kind == BillKind.acompte) _f(_deposit, 'Acompte (% du total)', icon: Icons.percent, kb: TextInputType.number),
            if (kind.hasPrices) _f(_discount, 'Remise (%)', icon: Icons.percent, kb: TextInputType.number),
          ]),
          if (kind.hasPrices)
            Row(children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Appliquer la TVA'),
                  value: _withVat,
                  onChanged: (v) => setState(() {
                    _withVat = v;
                    _rebuild();
                  }),
                ),
              ),
              const SizedBox(width: 10),
              DropdownButton<String>(
                value: _currency,
                onChanged: (v) => setState(() {
                  _currency = v ?? 'EUR';
                  _rebuild();
                }),
                items: [for (final c in kCurrencies) DropdownMenuItem(value: c.code, child: Text('${c.symbol} — ${c.plural}', style: const TextStyle(fontSize: 12.5)))],
              ),
            ]),
        ],
      ),
      if (kind.isDelivery)
        FormCard(
          title: 'Livraison',
          icon: Icons.local_shipping_outlined,
          children: [
            TwoColumns(breakpoint: 520, gap: 14, children: [
              _f(_delivAddress, 'Lieu de livraison', icon: Icons.place_outlined, multi: true),
              _f(_carrier, 'Transporteur ou livreur', icon: Icons.local_shipping_outlined),
              _f(_delivDate, 'Date de livraison', icon: Icons.event_outlined, date: true),
            ]),
          ],
        ),
      FormCard(
        title: kind.hasPrices ? 'Lignes de facturation' : 'Articles livrés',
        icon: Icons.list_alt_outlined,
        children: [
          for (var i = 0; i < _lines.length; i++) _lineRow(i),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                final l = _LineCtl(vat: _lines.isEmpty ? '20' : _lines.last.vat.text);
                for (final c in l.all) {
                  c.addListener(_later);
                }
                _lines.add(l);
              }),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter une ligne'),
            ),
          ),
          if (kind.hasPrices) ...[const SizedBox(height: 8), _totals()],
        ],
      ),
      if (kind.hasPrices) _banksCard(),
      FormCard(
        title: 'Conditions et remarques',
        icon: Icons.notes_outlined,
        help: 'Pénalités de retard, délai de paiement, mentions légales… Une ligne par remarque.',
        children: [_f(_notes, 'Texte affiché en bas du document', multi: true, icon: Icons.notes_outlined)],
      ),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [TwoColumns(breakpoint: 860, children: cards), Text('Document généré à titre indicatif : vérifiez les mentions obligatoires selon la réglementation de votre pays.', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)), const SizedBox(height: 80)]);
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
        title: Text(kind.label, overflow: TextOverflow.ellipsis),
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
