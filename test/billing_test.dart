import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/elements.dart';
import 'package:studio_contrats/engine/billing.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';

void main() {
  test('Nombres en toutes lettres : règles du français', () {
    final cases = {
      0: 'zéro',
      1: 'un',
      21: 'vingt et un',
      71: 'soixante et onze',
      80: 'quatre-vingts',
      81: 'quatre-vingt-un',
      91: 'quatre-vingt-onze',
      100: 'cent',
      200: 'deux cents',
      201: 'deux cent un',
      1000: 'mille',
      2000: 'deux mille',
      80000: 'quatre-vingt mille',
      200000: 'deux cent mille',
      500000: 'cinq cent mille',
      1250000: 'un million deux cent cinquante mille',
      2000000: 'deux millions',
      200000000: 'deux cents millions',
      1234567: 'un million deux cent trente-quatre mille cinq cent soixante-sept',
      3000000000: 'trois milliards',
    };
    cases.forEach((n, w) => expect(numberToWordsFr(n), w, reason: '$n'));
  });

  test('Montants : mise en forme et somme en lettres', () {
    final eur = currencyByCode('EUR'), chf = currencyByCode('CHF');
    expect(formatMoney(1250000, eur), '1\u00A0250\u00A0000,00\u00A0€');
    expect(formatMoney(1234.5, eur, symbol: false), '1\u00A0234,50');
    expect(moneyInWords(500000, chf), 'Cinq cent mille francs suisses');
    expect(moneyInWords(1, eur), 'Un euro');
    expect(moneyInWords(12.5, eur), 'Douze euros et cinquante centimes');
    expect(parseAmount('1 250 000 €'), 1250000);
    expect(parseAmount('12,5'), 12.5);
  });

  InvoiceData data(BillKind k) => InvoiceData(
        kind: k,
        number: 'FAC-2026-001',
        date: '15/03/2026',
        dueDate: '14/04/2026',
        issuer: BillParty(name: 'Société EXEMPLE SARL', address: 'Lyon', phone: '01', email: 'a@b.c', taxId: '123'),
        client: BillParty(name: 'Client', address: 'Bordeaux'),
        lines: [BillLine(label: 'Conseil', qty: 2, unitPrice: 150000, vat: 18), BillLine(label: 'Matériel', qty: 5, unitPrice: 42000, vat: 18)],
        bank: BankAccount(bank: 'Banque Exemple', holder: 'Société EXEMPLE', accountNumber: '0123', rib: '30006 00001', iban: 'FR76 0000', bic: 'EXAMFRPP'),
        notes: 'Paiement à 30 jours.\nPénalité de retard : 1 % par mois.',
        deliveryAddress: 'Lyon',
        carrier: 'Transports Express',
        discountPercent: 10,
      );

  test('Facture : totaux HT, remise, TVA, TTC et acompte', () {
    final d = data(BillKind.facture);
    expect(d.subtotal, 510000);
    expect(d.discount, 51000);
    expect(d.net, 459000);
    expect(d.vatAmount, closeTo(82620, 0.01));
    expect(d.totalTtc, closeTo(541620, 0.01));
    final a = data(BillKind.acompte)..depositPercent = 30;
    expect(a.amountDue, closeTo(162486, 0.01));
    expect(data(BillKind.avoir).amountDue, closeTo(-541620, 0.01));
    final noVat = data(BillKind.facture)..withVat = false;
    expect(noVat.totalTtc, 459000);
  });

  test('Chaque type de facture et chaque présentation se construit, se mesure et se recharge', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final k in BillKind.values) {
      for (final l in kBillLayouts) {
        final m = buildInvoice(data(k), layoutId: l.id);
        final layout = paginate(m);
        expect(layout.pageCount, greaterThanOrEqualTo(1), reason: '${k.name}/${l.id}');
        final text = m.blocks.whereType<Paragraph>().map((p) => p.text).join(' ');
        expect(text, contains(k.title.substring(0, 6)));
        final back = DocModel.fromJsonString(m.toJsonString());
        expect(back.blocks.length, m.blocks.length);
      }
    }
    final m = buildInvoice(data(BillKind.facture));
    final all = m.blocks.whereType<TableBlock>().expand((t) => t.cells).expand((r) => r).map((c) => c.map((x) => x.text).join()).join(' | ');
    expect(all, contains('541\u00A0620'));
    expect(all, contains('FR76 0000'));
    expect(all, contains('Banque Exemple'));
    final words = m.blocks.whereType<Paragraph>().map((p) => p.text).join(' ');
    expect(words, contains('Cinq cent quarante et un mille six cent vingt euros'));
    // un bon de livraison n'affiche aucun prix
    final bl = buildInvoice(data(BillKind.bonLivraison));
    final blText = bl.blocks.whereType<TableBlock>().expand((t) => t.cells).expand((r) => r).map((c) => c.map((x) => x.text).join()).join(' | ');
    expect(blText, isNot(contains('150\u00A0000')));
    expect(blText, contains('Qté livrée'));
  });

  test('Ordres de virement : quatre types, deux présentations, total des bénéficiaires', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final k in TransferKind.values) {
      for (final l in kTransferLayouts) {
        final d = TransferData(
          kind: k,
          number: 'VIR-2026-001',
          date: '15/03/2026',
          orderer: BillParty(name: 'Société EXEMPLE', address: 'Lyon'),
          debit: BankAccount(bank: 'Banque Exemple', accountNumber: '0123', rib: '30006', iban: 'FR76', bic: 'EXAMFRPP'),
          beneficiaries: [Beneficiary(name: 'Bénéficiaire A', bank: 'B', account: '999', amount: 250000, reason: 'Facture'), if (k == TransferKind.groupe) Beneficiary(name: 'Bénéficiaire B', amount: 100000)],
          country: 'France',
        );
        final m = buildTransferOrder(d, layoutId: l.id);
        expect(paginate(m).pageCount, greaterThanOrEqualTo(1), reason: '${k.name}/${l.id}');
        final text = m.blocks.whereType<Paragraph>().map((p) => p.text).join(' ');
        expect(text, contains('ORDRE DE VIREMENT'));
        final tables = m.blocks.whereType<TableBlock>().expand((t) => t.cells).expand((r) => r).map((c) => c.map((x) => x.text).join()).join(' | ');
        expect(tables, contains(k == TransferKind.groupe ? '350\u00A0000' : 'Deux cent cinquante mille euros'));
        if (k == TransferKind.international) expect(tables, contains('France'));
        if (k == TransferKind.permanent) expect(tables, contains('Périodicité'));
      }
    }
  });

  test('Tableau : largeurs de colonnes personnalisées enregistrées et rechargées', () {
    final t = TableBlock.empty(2, 3)..weights = [0.5, 0.25, 0.25];
    expect(t.fractions, [0.5, 0.25, 0.25]);
    final back = TableBlock.fromJson(t.toJson());
    expect(back.weights, [0.5, 0.25, 0.25]);
    back.addColumn();
    expect(back.weights, isNull);
    expect(back.fractions.length, 4);
  });

  test('Logo : ajouté en élément libre sur la première page, remplaçable et retirable', () {
    final m = buildInvoice(data(BillKind.facture));
    attachBillingLogo(m, 'logo-1');
    expect(m.elements.where((e) => e.name == kBillingLogoName).length, 1);
    final e = m.elements.first;
    expect(e.assetId, 'logo-1');
    expect(e.scope, PageScope.first);
    expect(e.locked, isFalse);
    attachBillingLogo(m, 'logo-2');
    expect(m.elements.length, 1);
    expect(m.elements.first.assetId, 'logo-2');
    final back = DocModel.fromJsonString(m.toJsonString());
    expect(back.elements.single.assetId, 'logo-2');
    attachBillingLogo(m, null);
    expect(m.elements, isEmpty);
  });

  test('montant en lettres à partir d’un texte libre', () {
    expect(montantEnLettres('12 500 €'), 'Douze mille cinq cents euros');
    expect(montantEnLettres('3000 CHF'), 'Trois mille francs suisses');
    expect(montantEnLettres('1 250,50 €'), contains('cinquante centimes'));
    expect(montantEnLettres('1 euro'), 'Un euro');
    expect(montantEnLettres(''), isNull);
    expect(montantEnLettres('à définir'), isNull);
  });
}
