import '../core/ids.dart';
import 'design.dart';
import 'elements.dart';
import 'model.dart';

// ---------------------------------------------------------------------------
// Nombres en toutes lettres (français) et montants.
// ---------------------------------------------------------------------------

const _units = [
  'zéro', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', 'neuf', 'dix', 'onze', 'douze', 'treize', 'quatorze', 'quinze', 'seize',
  'dix-sept', 'dix-huit', 'dix-neuf'
];
const _tens = ['', '', 'vingt', 'trente', 'quarante', 'cinquante', 'soixante'];

String _lt100(int n, {required bool terminal}) {
  if (n < 20) return _units[n];
  final t = n ~/ 10, u = n % 10;
  if (t == 7 || t == 9) {
    final base = t == 7 ? 'soixante' : 'quatre-vingt';
    if (t == 7 && u == 1) return 'soixante et onze';
    return '$base-${_units[10 + u]}';
  }
  if (t == 8) return u == 0 ? (terminal ? 'quatre-vingts' : 'quatre-vingt') : 'quatre-vingt-${_units[u]}';
  if (u == 0) return _tens[t];
  return u == 1 ? '${_tens[t]} et un' : '${_tens[t]}-${_units[u]}';
}

String _lt1000(int n, {required bool terminal}) {
  final h = n ~/ 100, r = n % 100;
  final parts = <String>[];
  if (h > 0) {
    if (h == 1) {
      parts.add('cent');
    } else {
      parts.add('${_units[h]} cent${r == 0 && terminal ? 's' : ''}');
    }
  }
  if (r > 0) parts.add(_lt100(r, terminal: terminal));
  return parts.join(' ');
}

/// Écrit un entier positif en toutes lettres (« mille deux cent trente-quatre »).
String numberToWordsFr(int n) {
  if (n == 0) return 'zéro';
  if (n < 0) return 'moins ${numberToWordsFr(-n)}';
  final parts = <String>[];
  final milliards = n ~/ 1000000000;
  final millions = (n ~/ 1000000) % 1000;
  final milliers = (n ~/ 1000) % 1000;
  final reste = n % 1000;
  if (milliards > 0) parts.add('${_lt1000(milliards, terminal: true)} milliard${milliards > 1 ? 's' : ''}');
  if (millions > 0) parts.add('${_lt1000(millions, terminal: true)} million${millions > 1 ? 's' : ''}');
  if (milliers > 0) parts.add(milliers == 1 ? 'mille' : '${_lt1000(milliers, terminal: false)} mille');
  if (reste > 0) parts.add(_lt1000(reste, terminal: true));
  return parts.join(' ');
}

class Currency {
  const Currency(this.code, this.symbol, this.plural, this.singular, this.decimals, this.subPlural);
  final String code, symbol, plural, singular;
  final int decimals;
  final String subPlural;
}

const kCurrencies = <Currency>[
  Currency('EUR', '€', 'euros', 'euro', 2, 'centimes'),
  Currency('GBP', '£', 'livres sterling', 'livre sterling', 2, 'pence'),
  Currency('CHF', 'CHF', 'francs suisses', 'franc suisse', 2, 'centimes'),
  Currency('USD', '\$', 'dollars', 'dollar', 2, 'cents'),
  Currency('CAD', 'CAD', 'dollars canadiens', 'dollar canadien', 2, 'cents'),
];

Currency currencyByCode(String? code) => kCurrencies.firstWhere((c) => c.code == code, orElse: () => kCurrencies.first);

/// Somme en toutes lettres : « Cinq cent mille euros ».
String moneyInWords(double amount, Currency cur) {
  final neg = amount < 0;
  final v = amount.abs();
  final whole = v.floor();
  final cents = ((v - whole) * 100).round();
  final w = numberToWordsFr(whole);
  var s = '$w ${whole > 1 ? cur.plural : cur.singular}';
  if (cur.decimals > 0 && cents > 0) s += ' et ${numberToWordsFr(cents)} ${cur.subPlural}';
  s = s[0].toUpperCase() + s.substring(1);
  return neg ? 'Moins ${s[0].toLowerCase()}${s.substring(1)}' : s;
}

/// 1250000 → « 1 250 000 » (espaces insécables), avec décimales selon la devise.
String formatMoney(double v, Currency cur, {bool symbol = true}) {
  final neg = v < 0;
  final fixed = v.abs().toStringAsFixed(cur.decimals);
  final parts = fixed.split('.');
  final intPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '\u00A0');
  final s = parts.length > 1 ? '$intPart,${parts[1]}' : intPart;
  return '${neg ? '-' : ''}$s${symbol ? '\u00A0${cur.symbol}' : ''}';
}

double parseAmount(String s) {
  final c = s.replaceAll(RegExp(r'[\s\u00A0\u202F]'), '').replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.\-]'), '');
  return double.tryParse(c) ?? 0;
}

// ---------------------------------------------------------------------------
// Données
// ---------------------------------------------------------------------------

class BillParty {
  BillParty({this.name = '', this.address = '', this.phone = '', this.email = '', this.taxId = ''});
  String name, address, phone, email, taxId;

  bool get isEmpty => name.trim().isEmpty && address.trim().isEmpty;

  Map<String, Object?> toJson() => {'name': name, 'address': address, 'phone': phone, 'email': email, 'taxId': taxId};
  factory BillParty.fromJson(Map<String, Object?> m) => BillParty(
      name: (m['name'] as String?) ?? '',
      address: (m['address'] as String?) ?? '',
      phone: (m['phone'] as String?) ?? '',
      email: (m['email'] as String?) ?? '',
      taxId: (m['taxId'] as String?) ?? '');
}

class BankAccount {
  BankAccount({this.bank = '', this.holder = '', this.accountNumber = '', this.rib = '', this.iban = '', this.bic = '', this.agency = ''});
  String bank, holder, accountNumber, rib, iban, bic, agency;

  bool get isEmpty => [bank, holder, accountNumber, rib, iban, bic].every((s) => s.trim().isEmpty);

  Map<String, Object?> toJson() =>
      {'bank': bank, 'holder': holder, 'accountNumber': accountNumber, 'rib': rib, 'iban': iban, 'bic': bic, 'agency': agency};
  factory BankAccount.fromJson(Map<String, Object?> m) => BankAccount(
      bank: (m['bank'] as String?) ?? '',
      holder: (m['holder'] as String?) ?? '',
      accountNumber: (m['accountNumber'] as String?) ?? '',
      rib: (m['rib'] as String?) ?? '',
      iban: (m['iban'] as String?) ?? '',
      bic: (m['bic'] as String?) ?? '',
      agency: (m['agency'] as String?) ?? '');
}

class BillLine {
  BillLine({this.label = '', this.qty = 1, this.unitPrice = 0, this.vat = 0, this.ref = ''});
  String label, ref;
  double qty, unitPrice, vat;

  double get total => qty * unitPrice;
}

enum BillKind { facture, proforma, acompte, avoir, factureLivraison, bonLivraison }

extension BillKindInfo on BillKind {
  String get title => switch (this) {
        BillKind.facture => 'FACTURE',
        BillKind.proforma => 'FACTURE PROFORMA',
        BillKind.acompte => 'FACTURE D’ACOMPTE',
        BillKind.avoir => 'FACTURE D’AVOIR',
        BillKind.factureLivraison => 'FACTURE DE LIVRAISON',
        BillKind.bonLivraison => 'BON DE LIVRAISON',
      };
  String get label => switch (this) {
        BillKind.facture => 'Facture',
        BillKind.proforma => 'Facture proforma',
        BillKind.acompte => 'Facture d’acompte',
        BillKind.avoir => 'Facture d’avoir',
        BillKind.factureLivraison => 'Facture de livraison',
        BillKind.bonLivraison => 'Bon de livraison',
      };
  String get description => switch (this) {
        BillKind.facture => 'Facture classique avec TVA, échéance et coordonnées bancaires.',
        BillKind.proforma => 'Estimation avant commande, sans valeur comptable.',
        BillKind.acompte => 'Demande d’un acompte en pourcentage du total.',
        BillKind.avoir => 'Annule ou réduit une facture déjà émise.',
        BillKind.factureLivraison => 'Facture accompagnant une livraison, avec lieu et transporteur.',
        BillKind.bonLivraison => 'Liste des articles livrés, à faire signer à la réception.',
      };
  String get prefix => switch (this) {
        BillKind.facture => 'FAC',
        BillKind.proforma => 'PRO',
        BillKind.acompte => 'ACO',
        BillKind.avoir => 'AVO',
        BillKind.factureLivraison => 'FLV',
        BillKind.bonLivraison => 'BL',
      };
  bool get hasPrices => this != BillKind.bonLivraison;
  bool get isDelivery => this == BillKind.factureLivraison || this == BillKind.bonLivraison;
}

class InvoiceData {
  InvoiceData({
    required this.kind,
    this.number = '',
    this.date = '',
    this.dueDate = '',
    this.reference = '',
    BillParty? issuer,
    BillParty? client,
    List<BillLine>? lines,
    this.currency = 'EUR',
    this.withVat = true,
    this.discountPercent = 0,
    this.depositPercent = 30,
    this.paymentMode = '',
    this.bank,
    this.notes = '',
    this.deliveryAddress = '',
    this.carrier = '',
    this.deliveryDate = '',
    this.relatedInvoice = '',
    this.place = '',
  })  : issuer = issuer ?? BillParty(),
        client = client ?? BillParty(),
        lines = lines ?? [];

  BillKind kind;
  String number, date, dueDate, reference, paymentMode, notes, deliveryAddress, carrier, deliveryDate, relatedInvoice, place;
  BillParty issuer, client;
  List<BillLine> lines;
  String currency;
  bool withVat;
  double discountPercent, depositPercent;
  BankAccount? bank;

  Currency get cur => currencyByCode(currency);

  double get subtotal => lines.fold(0, (a, l) => a + l.total);
  double get discount => subtotal * discountPercent / 100;
  double get net => subtotal - discount;
  double get vatAmount => !withVat || subtotal == 0 ? 0 : lines.fold<double>(0, (a, l) => a + l.total * (1 - discountPercent / 100) * l.vat / 100);
  double get totalTtc => net + vatAmount;
  double get deposit => totalTtc * depositPercent / 100;

  /// Montant réellement demandé selon le type de document.
  double get amountDue => kind == BillKind.acompte ? deposit : (kind == BillKind.avoir ? -totalTtc : totalTtc);
}

// ---------------------------------------------------------------------------
// Construction des documents
// ---------------------------------------------------------------------------

const _muted = 0xFF666666;

Paragraph _p(String text,
    {bool bold = false, bool italic = false, double size = 11, int? color, ParaAlign align = ParaAlign.left, double after = 6, double before = 0, bool section = false}) {
  final p = Paragraph(
      preset: section ? ParaPreset.heading3 : ParaPreset.normal,
      runs: [TextRun(text, CharStyle(bold: bold, italic: italic, size: size, color: color ?? 0xFF000000))],
      align: align,
      spaceAfter: after,
      spaceBefore: before);
  return p;
}

List<TextRun> _c(String s, {bool bold = false, bool italic = false, double size = 10, int? color}) =>
    [TextRun(s, CharStyle(bold: bold, italic: italic, size: size, color: color ?? 0xFF000000))];

String _orBlank(String s, [String fallback = '']) => s.trim().isEmpty ? fallback : s.trim();

/// Gabarits d'une facture : mise en page et design proposés.
class BillLayout {
  const BillLayout(this.id, this.name, this.description, this.designId, this.paletteId);
  final String id, name, description, designId, paletteId;
}

const kBillLayouts = <BillLayout>[
  BillLayout('classique', 'Classique institutionnel', 'Sobre, encadré, adapté aux administrations et aux banques.', 'institution', 'marine'),
  BillLayout('moderne', 'Moderne épuré', 'Bandeau de couleur et grands espaces.', 'horizon', 'ocean'),
  BillLayout('bancaire', 'Bancaire détaillé', 'Coordonnées bancaires mises en avant, style cabinet.', 'corporate', 'ardoise'),
  BillLayout('geometrique', 'Géométrique', 'Carrés de couleur en angle, esprit conseil.', 'geometrique', 'sauge'),
];

BillLayout billLayoutById(String id) => kBillLayouts.firstWhere((l) => l.id == id, orElse: () => kBillLayouts.first);

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceAll('.', ',');

DocModel buildInvoice(InvoiceData d, {String layoutId = 'classique', String? designId, String? paletteId, bool withHeader = false}) {
  final lay = billLayoutById(layoutId);
  final pal = paletteById(paletteId ?? lay.paletteId);
  final c1 = pal.primary, c2 = pal.accent;
  final cur = d.cur;
  final blocks = <Block>[];
  final k = d.kind;
  final bankFocus = layoutId == 'bancaire';
  final borders = layoutId == 'classique' || layoutId == 'bancaire';

  // Titre et numéro
  blocks.add(_p(k.title, bold: true, size: layoutId == 'moderne' ? 26 : 22, color: c1, after: 2, align: layoutId == 'classique' ? ParaAlign.center : ParaAlign.left));
  blocks.add(_p('N° ${_orBlank(d.number, '________')}  —  Date : ${_orBlank(d.date, '__/__/____')}',
      size: 10.5, italic: true, color: _muted, after: 10, align: layoutId == 'classique' ? ParaAlign.center : ParaAlign.left));

  // Émetteur / client
  List<TextRun> label(String s) => _c(s, bold: true, size: 9, color: c2);
  List<List<List<TextRun>>> partyRows(BillParty a, BillParty b, String la, String lb) => [
        [label(la), label(lb)],
        [_c(_orBlank(a.name, '—'), bold: true, size: 11), _c(_orBlank(b.name, '—'), bold: true, size: 11)],
        [_c(_orBlank(a.address, ' ')), _c(_orBlank(b.address, ' '))],
        [_c(a.phone.trim().isEmpty ? ' ' : 'Tél. : ${a.phone.trim()}'), _c(b.phone.trim().isEmpty ? ' ' : 'Tél. : ${b.phone.trim()}')],
        [_c(a.email.trim().isEmpty ? ' ' : a.email.trim()), _c(b.email.trim().isEmpty ? ' ' : b.email.trim())],
        [_c(a.taxId.trim().isEmpty ? ' ' : 'N° d’identification : ${a.taxId.trim()}'), _c(b.taxId.trim().isEmpty ? ' ' : 'N° d’identification : ${b.taxId.trim()}')],
      ];
  blocks.add(TableBlock(
      borders: borders,
      cells: partyRows(d.issuer, d.client, withHeader ? 'ÉMETTEUR' : 'ÉMETTEUR', k == BillKind.bonLivraison ? 'DESTINATAIRE' : 'CLIENT')));
  blocks.add(Paragraph(spaceAfter: 4));

  // Informations du document
  final info = <List<String>>[
    ['Date', _orBlank(d.date, ' ')],
    if (k.hasPrices && k != BillKind.proforma) ['Échéance', _orBlank(d.dueDate, ' ')],
    if (k == BillKind.proforma) ['Valable jusqu’au', _orBlank(d.dueDate, ' ')],
    ['Référence', _orBlank(d.reference, ' ')],
    if (k == BillKind.avoir) ['Facture concernée', _orBlank(d.relatedInvoice, ' ')],
    if (k == BillKind.factureLivraison || k == BillKind.bonLivraison) ['Date de livraison', _orBlank(d.deliveryDate, ' ')],
    if (k.hasPrices) ['Mode de règlement', _orBlank(d.paymentMode, ' ')],
  ];
  blocks.add(TableBlock(borders: borders, cells: [
    [for (final i in info) label(i[0].toUpperCase())],
    [for (final i in info) _c(i[1], bold: true)],
  ]));
  if (k.isDelivery) {
    blocks.add(Paragraph(spaceAfter: 4));
    blocks.add(TableBlock(borders: borders, cells: [
      [label('LIEU DE LIVRAISON'), label('TRANSPORTEUR')],
      [_c(_orBlank(d.deliveryAddress, ' ')), _c(_orBlank(d.carrier, ' '))],
    ]));
  }
  blocks.add(Paragraph(spaceAfter: 6));

  // Lignes
  final rows = d.lines.isEmpty ? [BillLine()] : d.lines;
  if (k.hasPrices) {
    final cols = <String>['Désignation', 'Qté', 'Prix unitaire', if (d.withVat) 'TVA', 'Total'];
    final t = TableBlock(borders: true, cells: [
      [for (final s in cols) _c(s, bold: true, color: c1)]
    ]);
    t.weights = d.withVat ? [0.42, 0.08, 0.2, 0.08, 0.22] : [0.5, 0.1, 0.2, 0.2];
    for (final l in rows) {
      t.cells.add([
        _c(_orBlank(l.label, ' ')),
        _c(l.label.isEmpty && l.qty == 1 ? ' ' : _num(l.qty)),
        _c(l.label.isEmpty && l.unitPrice == 0 ? ' ' : formatMoney(l.unitPrice, cur, symbol: false)),
        if (d.withVat) _c(l.label.isEmpty ? ' ' : '${_num(l.vat)} %'),
        _c(l.label.isEmpty && l.unitPrice == 0 ? ' ' : formatMoney(k == BillKind.avoir ? -l.total : l.total, cur, symbol: false)),
      ]);
    }
    blocks.add(t);
    blocks.add(Paragraph(spaceAfter: 4));

    // Totaux
    final tot = <List<String>>[
      if (d.discountPercent > 0 || d.withVat) ['Total HT', formatMoney(d.subtotal * (k == BillKind.avoir ? -1 : 1), cur)],
      if (d.discountPercent > 0) ['Remise (${_num(d.discountPercent)} %)', formatMoney(-d.discount * (k == BillKind.avoir ? -1 : 1), cur)],
      if (d.withVat) ['TVA', formatMoney(d.vatAmount * (k == BillKind.avoir ? -1 : 1), cur)],
      [d.withVat ? 'Total TTC' : 'Total', formatMoney(d.totalTtc * (k == BillKind.avoir ? -1 : 1), cur)],
      if (k == BillKind.acompte) ['Acompte demandé (${_num(d.depositPercent)} %)', formatMoney(d.deposit, cur)],
    ];
    final totTable = TableBlock(borders: borders, cells: [
      for (var i = 0; i < tot.length; i++)
        [
          _c(' '),
          _c(tot[i][0], bold: i >= tot.length - (k == BillKind.acompte ? 2 : 1), color: i >= tot.length - (k == BillKind.acompte ? 2 : 1) ? c1 : null),
          _c(tot[i][1], bold: i >= tot.length - (k == BillKind.acompte ? 2 : 1), size: 10.5),
        ]
    ]);
    totTable.weights = [0.4, 0.3, 0.3];
    blocks.add(totTable);
    final due = d.amountDue;
    blocks.add(_p('Arrêtée la présente ${k == BillKind.proforma ? 'proforma' : k == BillKind.avoir ? 'facture d’avoir' : 'facture'} à la somme de : ${moneyInWords(due.abs(), cur)}.',
        italic: true, size: 10, before: 8, after: 8));
  } else {
    final t = TableBlock(borders: true, cells: [
      [for (final s in ['Référence', 'Désignation', 'Qté commandée', 'Qté livrée']) _c(s, bold: true, color: c1)]
    ]);
    t.weights = [0.16, 0.5, 0.17, 0.17];
    for (final l in rows) {
      t.cells.add([_c(_orBlank(l.ref, ' ')), _c(_orBlank(l.label, ' ')), _c(l.label.isEmpty ? ' ' : _num(l.qty)), _c(' ')]);
    }
    blocks.add(t);
    blocks.add(Paragraph(spaceAfter: 6));
  }

  // Coordonnées bancaires
  final b = d.bank;
  if (k.hasPrices && b != null && !b.isEmpty) {
    blocks.add(_p('COORDONNÉES BANCAIRES POUR LE RÈGLEMENT', bold: true, size: bankFocus ? 11 : 9.5, color: c2, after: 4, before: 4, section: true));
    final rowsBank = <List<String>>[
      ['Banque', b.bank],
      ['Titulaire du compte', b.holder],
      ['Agence', b.agency],
      ['Numéro de compte', b.accountNumber],
      ['RIB', b.rib],
      ['IBAN', b.iban],
      ['BIC / SWIFT', b.bic],
    ].where((r) => r[1].trim().isNotEmpty).toList();
    final bt = TableBlock(borders: borders, cells: [
      for (final r in rowsBank) [_c(r[0], bold: true, size: 9.5, color: c1), _c(r[1], bold: true, size: bankFocus ? 11 : 10)]
    ]);
    bt.weights = [0.32, 0.68];
    blocks.add(bt);
    blocks.add(_p('Merci d’indiquer le numéro ${_orBlank(d.number, 'du document')} dans le libellé de votre virement.',
        italic: true, size: 9.5, color: _muted, before: 4, after: 6));
  }

  if (d.notes.trim().isNotEmpty) {
    blocks.add(_p('CONDITIONS ET REMARQUES', bold: true, size: 9.5, color: c2, after: 3, before: 4, section: true));
    for (final line in d.notes.split('\n')) {
      if (line.trim().isNotEmpty) blocks.add(_p(line.trim(), size: 9.5, align: ParaAlign.justify, after: 3));
    }
  }

  // Signatures
  blocks.add(Paragraph(spaceAfter: 10));
  if (k == BillKind.bonLivraison || k == BillKind.factureLivraison) {
    blocks.add(TableBlock(borders: false, cells: [
      [_c('Le livreur', bold: true, color: c1), _c('CACHET', bold: true, size: 9, color: c2), _c('Reçu en bon état, le destinataire', bold: true, color: c1)],
      [_c('Nom et signature', italic: true, size: 9, color: _muted), _c(' '), _c('Nom, date et signature', italic: true, size: 9, color: _muted)],
      for (var i = 0; i < 4; i++) [_c(' '), _c(' '), _c(' ')],
    ]));
  } else {
    blocks.add(TableBlock(borders: false, cells: [
      [_c(k == BillKind.proforma ? 'Bon pour accord, le client' : 'Le client', bold: true, color: c1), _c('CACHET', bold: true, size: 9, color: c2), _c('Pour ${_orBlank(d.issuer.name, 'l’émetteur')}', bold: true, color: c1)],
      [_c('Date et signature', italic: true, size: 9, color: _muted), _c(' '), _c('Nom, fonction et signature', italic: true, size: 9, color: _muted)],
      for (var i = 0; i < 4; i++) [_c(' '), _c(' '), _c(' ')],
    ]));
  }
  if (d.place.trim().isNotEmpty) {
    blocks.insert(blocks.length - 1, _p('Fait à ${d.place.trim()}, le ${_orBlank(d.date, '__/__/____')}', size: 10, after: 4));
  }

  final model = DocModel(blocks: blocks);
  applyDesign(model, designId ?? lay.designId, pal.id);
  return model;
}

// ---------------------------------------------------------------------------
// Ordres de virement
// ---------------------------------------------------------------------------

enum TransferKind { simple, permanent, international, groupe }

extension TransferKindInfo on TransferKind {
  String get label => switch (this) {
        TransferKind.simple => 'Virement simple',
        TransferKind.permanent => 'Virement permanent',
        TransferKind.international => 'Virement international',
        TransferKind.groupe => 'Virement groupé',
      };
  String get title => switch (this) {
        TransferKind.simple => 'ORDRE DE VIREMENT BANCAIRE',
        TransferKind.permanent => 'ORDRE DE VIREMENT PERMANENT',
        TransferKind.international => 'ORDRE DE VIREMENT INTERNATIONAL',
        TransferKind.groupe => 'ORDRE DE VIREMENT GROUPÉ',
      };
  String get description => switch (this) {
        TransferKind.simple => 'Un virement unique vers un bénéficiaire.',
        TransferKind.permanent => 'Virement répété à intervalle régulier (loyer, mensualité…).',
        TransferKind.international => 'Virement vers l’étranger avec IBAN, BIC et frais.',
        TransferKind.groupe => 'Plusieurs bénéficiaires sur un seul ordre (salaires, fournisseurs…).',
      };
}

class Beneficiary {
  Beneficiary({this.name = '', this.bank = '', this.account = '', this.bic = '', this.amount = 0, this.reason = ''});
  String name, bank, account, bic, reason;
  double amount;
}

class TransferData {
  TransferData({
    required this.kind,
    this.number = '',
    this.date = '',
    this.place = '',
    this.executionDate = '',
    BillParty? orderer,
    BankAccount? debit,
    List<Beneficiary>? beneficiaries,
    this.currency = 'EUR',
    this.fees = 'SHA',
    this.frequency = 'Mensuelle',
    this.endDate = '',
    this.bankName = '',
    this.instructions = '',
    this.country = '',
  })  : orderer = orderer ?? BillParty(),
        debit = debit ?? BankAccount(),
        beneficiaries = beneficiaries ?? [Beneficiary()];

  TransferKind kind;
  String number, date, place, executionDate, currency, fees, frequency, endDate, bankName, instructions, country;
  BillParty orderer;
  BankAccount debit;
  List<Beneficiary> beneficiaries;

  Currency get cur => currencyByCode(currency);
  double get total => beneficiaries.fold(0, (a, b) => a + b.amount);
}

const kTransferLayouts = <BillLayout>[
  BillLayout('standard', 'Standard bancaire', 'Cadres nets, vocabulaire des banques.', 'institution', 'marine'),
  BillLayout('epure', 'Épuré moderne', 'Lignes fines, bandeau de couleur.', 'horizon', 'ardoise'),
];

DocModel buildTransferOrder(TransferData d, {String layoutId = 'standard', String? designId, String? paletteId}) {
  final lay = kTransferLayouts.firstWhere((l) => l.id == layoutId, orElse: () => kTransferLayouts.first);
  final pal = paletteById(paletteId ?? lay.paletteId);
  final c1 = pal.primary, c2 = pal.accent;
  final cur = d.cur;
  final blocks = <Block>[];
  List<TextRun> label(String s) => _c(s, bold: true, size: 9, color: c2);

  blocks.add(_p(d.kind.title, bold: true, size: layoutId == 'epure' ? 22 : 19, color: c1, after: 2, align: layoutId == 'epure' ? ParaAlign.left : ParaAlign.center));
  blocks.add(_p('Référence : ${_orBlank(d.number, '________')}  —  Date : ${_orBlank(d.date, '__/__/____')}',
      size: 10.5, italic: true, color: _muted, after: 10, align: layoutId == 'epure' ? ParaAlign.left : ParaAlign.center));

  blocks.add(TableBlock(borders: true, cells: [
    [label('À L’ATTENTION DE LA BANQUE'), label('DONNEUR D’ORDRE')],
    [_c(_orBlank(d.bankName.isEmpty ? d.debit.bank : d.bankName, '—'), bold: true, size: 11), _c(_orBlank(d.orderer.name, '—'), bold: true, size: 11)],
    [_c(d.debit.agency.trim().isEmpty ? ' ' : 'Agence : ${d.debit.agency.trim()}'), _c(_orBlank(d.orderer.address, ' '))],
    [_c(' '), _c(d.orderer.phone.trim().isEmpty ? ' ' : 'Tél. : ${d.orderer.phone.trim()}')],
  ]));
  blocks.add(Paragraph(spaceAfter: 6));

  blocks.add(_p('COMPTE À DÉBITER', bold: true, size: 9.5, color: c2, after: 3));
  final dbt = d.debit;
  final debitRows = <List<String>>[
    ['Titulaire', dbt.holder.isEmpty ? d.orderer.name : dbt.holder],
    ['Numéro de compte', dbt.accountNumber],
    ['RIB', dbt.rib],
    if (d.kind == TransferKind.international) ['IBAN', dbt.iban],
    if (d.kind == TransferKind.international) ['BIC / SWIFT', dbt.bic],
  ];
  final dt = TableBlock(borders: true, cells: [
    for (final r in debitRows) [_c(r[0], bold: true, size: 9.5, color: c1), _c(_orBlank(r[1], ' '), bold: true)]
  ]);
  dt.weights = [0.32, 0.68];
  blocks.add(dt);
  blocks.add(Paragraph(spaceAfter: 6));

  // Bénéficiaires
  if (d.kind == TransferKind.groupe) {
    blocks.add(_p('BÉNÉFICIAIRES', bold: true, size: 9.5, color: c2, after: 3, section: true));
    final t = TableBlock(borders: true, cells: [
      [for (final s in ['N°', 'Bénéficiaire', 'Banque', 'Compte / RIB', 'Motif', 'Montant']) _c(s, bold: true, color: c1, size: 9.5)]
    ]);
    t.weights = [0.05, 0.22, 0.17, 0.22, 0.14, 0.2];
    final list = d.beneficiaries.isEmpty ? [Beneficiary()] : d.beneficiaries;
    for (var i = 0; i < list.length; i++) {
      final b = list[i];
      t.cells.add([
        _c('${i + 1}', size: 9.5),
        _c(_orBlank(b.name, ' '), size: 9.5),
        _c(_orBlank(b.bank, ' '), size: 9.5),
        _c(_orBlank(b.account, ' '), size: 9.5),
        _c(_orBlank(b.reason, ' '), size: 9.5),
        _c(b.amount == 0 ? ' ' : formatMoney(b.amount, cur, symbol: false), size: 9.5),
      ]);
    }
    t.cells.add([_c(' '), _c('TOTAL', bold: true, color: c1), _c(' '), _c(' '), _c(' '), _c(formatMoney(d.total, cur), bold: true, size: 9.5)]);
    blocks.add(t);
  } else {
    final b = d.beneficiaries.isEmpty ? Beneficiary() : d.beneficiaries.first;
    blocks.add(_p('BÉNÉFICIAIRE', bold: true, size: 9.5, color: c2, after: 3, section: true));
    final rowsB = <List<String>>[
      ['Nom du bénéficiaire', b.name],
      ['Banque du bénéficiaire', b.bank],
      [d.kind == TransferKind.international ? 'IBAN' : 'Numéro de compte / RIB', b.account],
      if (d.kind == TransferKind.international) ['BIC / SWIFT', b.bic],
      if (d.kind == TransferKind.international && d.country.trim().isNotEmpty) ['Pays de destination', d.country],
    ];
    final bt = TableBlock(borders: true, cells: [
      for (final r in rowsB) [_c(r[0], bold: true, size: 9.5, color: c1), _c(_orBlank(r[1], ' '), bold: true)]
    ]);
    bt.weights = [0.32, 0.68];
    blocks.add(bt);
  }
  blocks.add(Paragraph(spaceAfter: 6));

  // Montant et conditions
  final amount = d.kind == TransferKind.groupe ? d.total : (d.beneficiaries.isEmpty ? 0.0 : d.beneficiaries.first.amount);
  final reason = d.kind == TransferKind.groupe ? '' : (d.beneficiaries.isEmpty ? '' : d.beneficiaries.first.reason);
  blocks.add(_p('MONTANT ET CONDITIONS', bold: true, size: 9.5, color: c2, after: 3, section: true));
  final cond = <List<String>>[
    ['Montant en chiffres', amount == 0 ? ' ' : formatMoney(amount, cur)],
    ['Montant en lettres', amount == 0 ? ' ' : moneyInWords(amount, cur)],
    if (reason.trim().isNotEmpty || d.kind != TransferKind.groupe) ['Motif du virement', _orBlank(reason, ' ')],
    ['Date d’exécution', _orBlank(d.executionDate, ' ')],
    if (d.kind == TransferKind.permanent) ['Périodicité', d.frequency],
    if (d.kind == TransferKind.permanent) ['Date de fin', _orBlank(d.endDate, 'Jusqu’à révocation')],
    if (d.kind == TransferKind.international) ['Frais', d.fees == 'OUR' ? 'À ma charge (OUR)' : d.fees == 'BEN' ? 'À la charge du bénéficiaire (BEN)' : 'Partagés (SHA)'],
  ];
  final ct = TableBlock(borders: true, cells: [
    for (final r in cond) [_c(r[0], bold: true, size: 9.5, color: c1), _c(r[1], bold: true)]
  ]);
  ct.weights = [0.32, 0.68];
  blocks.add(ct);

  if (d.instructions.trim().isNotEmpty) {
    blocks.add(_p('Instructions particulières : ${d.instructions.trim()}', size: 10, before: 8, after: 4));
  }
  blocks.add(_p(
      'Je vous prie de bien vouloir exécuter le présent ordre de virement par le débit du compte indiqué ci-dessus. '
      'Je certifie l’exactitude des informations fournies et vous autorise à débiter mon compte du montant correspondant, frais éventuels compris.',
      size: 10,
      align: ParaAlign.justify,
      before: 10,
      after: 8));
  blocks.add(_p('Fait à ${_orBlank(d.place, '__________')}, le ${_orBlank(d.date, '__/__/____')}', bold: true, size: 10.5, after: 8));
  blocks.add(TableBlock(borders: false, cells: [
    [_c('Le donneur d’ordre', bold: true, color: c1), _c('CACHET ET VISA DE LA BANQUE', bold: true, size: 9, color: c2)],
    [_c('Nom et signature', italic: true, size: 9, color: _muted), _c('Reçu le …… / …… / ……', italic: true, size: 9, color: _muted)],
    for (var i = 0; i < 4; i++) [_c(' '), _c(' ')],
  ]));

  final model = DocModel(blocks: blocks);
  applyDesign(model, designId ?? lay.designId, pal.id);
  return model;
}

/// Place le logo de l'entreprise en haut à droite de la première page.
/// C'est un élément libre : il se déplace, se redimensionne, se remplace ou se supprime dans l'éditeur.
void attachBillingLogo(DocModel m, String? assetId) {
  m.elements.removeWhere((e) => e.name == kBillingLogoName);
  if (assetId == null) return;
  final s = m.setup;
  const w = 96.0, h = 64.0;
  m.elements.add(DocElement(
      id: newId(),
      kind: ElementKind.image,
      assetId: assetId,
      name: kBillingLogoName,
      x: s.pageWidth - s.marginRight - w,
      y: s.marginTop,
      w: w,
      h: h,
      front: true,
      scope: PageScope.first));
}

const kBillingLogoName = 'Logo de l’entreprise';

/// Montant écrit en toutes lettres à partir d'un texte comme « 12 500,50 € » ou « 3000 CHF ».
/// Retourne null si le texte ne contient pas de montant exploitable. L'euro est la devise par défaut.
String? montantEnLettres(String montant) {
  final s = montant.trim();
  if (s.isEmpty || !RegExp(r'\d').hasMatch(s)) return null;
  final low = s.toLowerCase();
  final code = low.contains('chf') || low.contains('fr. s')
      ? 'CHF'
      : low.contains('£') || low.contains('gbp')
          ? 'GBP'
          : low.contains('cad')
              ? 'CAD'
              : low.contains('\$') || low.contains('usd')
                  ? 'USD'
                  : 'EUR';
  final v = parseAmount(s);
  if (v <= 0) return null;
  return moneyInWords(v, currencyByCode(code));
}
