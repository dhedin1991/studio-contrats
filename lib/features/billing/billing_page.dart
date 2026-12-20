import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/form_kit.dart';
import '../../engine/billing.dart';
import '../../engine/model.dart';
import '../templates/page_thumb.dart';
import 'invoice_wizard.dart';
import 'transfer_wizard.dart';

InvoiceData _sampleInvoice(BillKind k) => InvoiceData(
      kind: k,
      number: '${k.prefix}-2026-001',
      date: '15/03/2026',
      dueDate: '14/04/2026',
      issuer: BillParty(name: 'Société EXEMPLE SARL', address: 'Rue des Entrepreneurs, Cotonou', phone: '+229 01 00 00 00 00', email: 'contact@exemple.bj'),
      client: BillParty(name: 'Client Modèle', address: 'Avenue de la Marina, Porto-Novo'),
      lines: [BillLine(ref: 'A01', label: 'Prestation de conseil', qty: 2, unitPrice: 150000, vat: 18), BillLine(ref: 'A02', label: 'Fourniture de matériel', qty: 5, unitPrice: 42000, vat: 18)],
      paymentMode: 'Virement bancaire',
      bank: BankAccount(bank: 'Banque Exemple', holder: 'Société EXEMPLE SARL', accountNumber: '0123456789', rib: 'BJ00 0000 0000 0123 4567 89'),
    );

TransferData _sampleTransfer(TransferKind k) => TransferData(
      kind: k,
      number: 'VIR-2026-001',
      date: '15/03/2026',
      orderer: BillParty(name: 'Société EXEMPLE SARL', address: 'Cotonou'),
      debit: BankAccount(bank: 'Banque Exemple', accountNumber: '0123456789', rib: 'BJ00 0000 0000 0123 4567 89'),
      beneficiaries: [
        Beneficiary(name: 'Bénéficiaire Modèle', bank: 'Autre Banque', account: '9876543210', amount: 250000, reason: 'Règlement facture'),
        if (k == TransferKind.groupe) Beneficiary(name: 'Second bénéficiaire', bank: 'Autre Banque', account: '1122334455', amount: 180000, reason: 'Salaire'),
      ],
    );

/// Module « Factures et virements » : factures, proforma, avoirs, livraisons et ordres de virement.
class BillingPage extends ConsumerWidget {
  const BillingPage({super.key});

  Widget _card(BuildContext context, {required String title, required String description, required DocModel sample, required VoidCallback onTap}) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 78, child: PageThumb(model: sample, width: 78)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 4),
                Text(description, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                Row(children: [Icon(Icons.add_circle_outline, size: 16, color: scheme.primary), const SizedBox(width: 4), Text('Créer', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600, fontSize: 12.5))]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String t, String sub) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text(sub, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => w));
    return ListView(padding: const EdgeInsets.all(16), children: [
      TwoColumns(breakpoint: 760, gap: 20, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title(context, 'Factures et livraisons', 'Numérotation automatique, TVA, montant en lettres, coordonnées bancaires, cachet et signature.'),
          for (final k in BillKind.values)
            _card(context, title: k.label, description: k.description, sample: buildInvoice(_sampleInvoice(k), layoutId: k == BillKind.bonLivraison ? 'moderne' : 'classique'), onTap: () => open(InvoiceWizard(kind: k))),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title(context, 'Ordres de virement bancaire', 'Plusieurs modèles : simple, permanent, international et groupé. Comptes enregistrés une fois.'),
          for (final k in TransferKind.values)
            _card(context, title: k.label, description: k.description, sample: buildTransferOrder(_sampleTransfer(k), layoutId: k == TransferKind.permanent || k == TransferKind.groupe ? 'epure' : 'standard'), onTap: () => open(TransferWizard(kind: k))),
        ]),
      ]),
    ]);
  }
}
