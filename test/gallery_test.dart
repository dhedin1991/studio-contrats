import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/billing.dart';
import 'package:studio_contrats/engine/design.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/signature.dart';
import 'package:studio_contrats/engine/signature_presets.dart';
import 'package:studio_contrats/engine/stamp_presets.dart';
import 'package:studio_contrats/engine/templates.dart';
import 'package:studio_contrats/export/page_raster.dart';
import 'package:studio_contrats/features/signatures/signature_painter.dart';
import 'package:studio_contrats/features/stamps/stamp_painter.dart';

void dumpFile(String name, Uint8List bytes) {
  Directory('test_out').createSync(recursive: true);
  File('test_out/$name').writeAsBytesSync(bytes);
  final b64 = base64Encode(bytes);
  const n = 3000;
  final parts = (b64.length / n).ceil();
  for (var i = 0; i < parts; i++) {
    // ignore: avoid_print
    print('@@FILE $name $i $parts ${b64.substring(i * n, (i + 1) * n > b64.length ? b64.length : (i + 1) * n)}');
  }
}

Future<void> loadFonts() async {
  const files = {
    'Carlito': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Caladea': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LiberationSans': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LiberationSerif': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Lora': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'EBGaramond': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'PlayfairDisplay': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Montserrat': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'OpenSans': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LibreBaskerville': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Gelasio': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Cousine': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Roboto': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'NotoSans': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'NotoSerif': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'SourceSans3': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'SourceSerif4': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'FiraSans': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LibreFranklin': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Poppins': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Raleway': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Nunito': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'PTSerif': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Merriweather': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'CrimsonPro': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'LibreBodoni': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Cinzel': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'DancingScript': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'ComicNeue': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
    'Anton': ['Regular', 'Bold', 'Italic', 'BoldItalic'],
  };
  for (final e in files.entries) {
    final loader = FontLoader(e.key);
    for (final s in e.value) {
      loader.addFont(rootBundle.load('assets/fonts/${e.key}-$s.ttf'));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Galerie : chaque design, avec de vraies polices', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      final t = templateById('pret-interets')!;
      for (final d in ['prestige', 'institution', 'moderne', 'classique', 'elegance', 'notarial', 'corporate', 'horizon', 'aurore', 'ardoise', 'geometrique', 'minimal']) {
        final m = buildTemplate(t, designId: d, paletteId: d == 'prestige' ? 'marine' : kPalettes[d.length % kPalettes.length].id, withHeader: true, now: DateTime(2026, 12, 10));
        m.header
          ..enabled = true
          ..company = 'DUPONT & ASSOCIÉS'
          ..address = '12 rue des Lilas, Lyon'
          ..phone = '+33 1 00 00 00 00'
          ..email = 'contact@exemple.fr'
          ..template = const {'prestige', 'elegance', 'classique', 'notarial'}.contains(d) ? 1 : 0;
        m.fields.addAll({
          'partie_1': 'Alice D.',
          'partie_2': 'Société EXEMPLE SARL',
          'adresse_partie_1': '3 avenue de la Gare, Bordeaux',
          'adresse_partie_2': '12 rue des Lilas, Lyon',
          'montant': '5 000 €',
          'lieu': 'Lyon',
          'numero_contrat': '2026-014',
        });
        final layout = paginate(m);
        final png = await renderPagePng(layout, m, const {}, 0, scale: 1.0);
        dumpFile('design_$d.png', png);
        if (d == 'prestige') {
          final last = await renderPagePng(layout, m, const {}, layout.pageCount - 1, scale: 1.0);
          dumpFile('design_prestige_derniere.png', last);
        }
      }
    });
  });

  testWidgets('Galerie : papier sombre et papier blanc', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      final t = templateById('pret-interets')!;
      for (final d in ['prestige', 'horizon', 'geometrique']) {
        final m = buildTemplate(t, designId: d, paletteId: 'marine', withHeader: true, now: DateTime(2026, 12, 10));
        m.header
          ..enabled = true
          ..company = 'DUPONT & ASSOCIÉS'
          ..address = '12 rue des Lilas, Lyon'
          ..phone = '+33 1 00 00 00 00'
          ..email = 'contact@exemple.fr';
        m.fields.addAll({'partie_1': 'Alice D.', 'partie_2': 'Société EXEMPLE SARL', 'montant': '5 000 €', 'lieu': 'Lyon', 'numero_contrat': 'CT-2026-014'});
        final layout = paginate(m);
        dumpFile('papier_${d}_blanc.png', await renderPagePng(layout, m, const {}, 0, scale: 0.9));
        dumpFile('papier_${d}_sombre.png', await renderPagePng(layout, m, const {}, 0, scale: 0.9, darkPaper: true));
      }
    });
  });

  testWidgets('Galerie : spécimen des polices', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      final m = DocModel(blocks: [
        for (final e in kFonts.entries) ...[
          Paragraph(spaceAfter: 0, runs: [TextRun(e.value, const CharStyle(size: 8, color: 0xFF666666))]),
          Paragraph(spaceAfter: 5, runs: [
            TextRun('Article 1 — Objet du contrat. « Le Prêteur remet 10 000 € à l’Emprunteur » ', CharStyle(font: e.key, size: 12)),
            TextRun('gras ', CharStyle(font: e.key, size: 12, bold: true)),
            TextRun('italique ', CharStyle(font: e.key, size: 12, italic: true)),
            TextRun('gras italique', CharStyle(font: e.key, size: 12, bold: true, italic: true)),
          ]),
        ],
      ]);
      final lay = paginate(m);
      for (var pg = 0; pg < lay.pageCount; pg++) {
        dumpFile('polices_${pg + 1}.png', await renderPagePng(lay, m, const {}, pg, scale: 1.0));
      }
    });
  });

  testWidgets('Galerie : factures et ordres de virement', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      InvoiceData inv(BillKind k) => InvoiceData(
            kind: k,
            number: '${k.prefix}-2026-014',
            date: '15/12/2026',
            dueDate: '14/01/2027',
            reference: 'CMD-0456',
            paymentMode: 'Virement bancaire',
            place: 'Lyon',
            issuer: BillParty(name: 'DUPONT & ASSOCIÉS SARL', address: '12 rue des Lilas, Lyon', phone: '+33 1 00 00 00 00', email: 'contact@exemple.fr', taxId: 'SIRET 000 000 000 00018'),
            client: BillParty(name: 'Société EXEMPLE SA', address: '3 avenue de la Gare, Bordeaux', phone: '+33 1 00 00 00 00'),
            lines: [
              BillLine(ref: 'A01', label: 'Mission de conseil et d’accompagnement', qty: 2, unitPrice: 150000, vat: 20),
              BillLine(ref: 'A02', label: 'Fourniture de matériel informatique', qty: 5, unitPrice: 42000, vat: 20),
              BillLine(ref: 'A03', label: 'Formation du personnel', qty: 1, unitPrice: 90000, vat: 20),
            ],
            bank: BankAccount(bank: 'Banque Exemple', holder: 'DUPONT & ASSOCIÉS SARL', agency: 'Lyon Centre', accountNumber: '0123456789', rib: '30006 00001 12345678901 89', iban: 'FR76 30006 00001 12345678901 89', bic: 'EXAMFRPP'),
            notes: 'Paiement à 30 jours. Pénalité de retard : 1 % par mois.',
            deliveryAddress: 'Entrepôt de Bordeaux',
            carrier: 'Transports Express',
            deliveryDate: '16/12/2026',
          );
      for (final l in kBillLayouts) {
        final m = buildInvoice(inv(BillKind.facture), layoutId: l.id);
        dumpFile('facture_${l.id}.png', await renderPagePng(paginate(m), m, const {}, 0, scale: 1.0));
      }
      for (final k in [BillKind.bonLivraison, BillKind.factureLivraison, BillKind.acompte, BillKind.avoir]) {
        final m = buildInvoice(inv(k), layoutId: 'moderne');
        dumpFile('facture_${k.name}.png', await renderPagePng(paginate(m), m, const {}, 0, scale: 1.0));
      }
      for (final k in TransferKind.values) {
        for (final l in kTransferLayouts) {
          final d = TransferData(
            kind: k,
            number: 'VIR-2026-007',
            date: '15/12/2026',
            place: 'Lyon',
            executionDate: '17/12/2026',
            orderer: BillParty(name: 'DUPONT & ASSOCIÉS SARL', address: '12 rue des Lilas, Lyon', phone: '+33 1 00 00 00 00'),
            debit: BankAccount(bank: 'Banque Exemple', agency: 'Lyon Centre', holder: 'DUPONT & ASSOCIÉS SARL', accountNumber: '0123456789', rib: '30006 00001 12345678901 89', iban: 'FR76 30006 00001 12345678901 89', bic: 'EXAMFRPP'),
            beneficiaries: [
              Beneficiary(name: 'Société EXEMPLE SA', bank: 'Autre Banque', account: 'FR76 3000 6000 0112 3456 7890 189', bic: 'AGRIFRPP', amount: 1250000, reason: 'Règlement facture FAC-2026-014'),
              if (k == TransferKind.groupe) Beneficiary(name: 'Kofi A.', bank: 'Banque X', account: '4455667788', amount: 180000, reason: 'Salaire novembre'),
              if (k == TransferKind.groupe) Beneficiary(name: 'Awa B.', bank: 'Banque Y', account: '1122334455', amount: 210000, reason: 'Salaire novembre'),
            ],
            country: 'France',
          );
          final m = buildTransferOrder(d, layoutId: l.id);
          dumpFile('virement_${k.name}_${l.id}.png', await renderPagePng(paginate(m), m, const {}, 0, scale: 1.0));
        }
      }
    });
  });

  testWidgets('Galerie : modèles de cachets et de signatures', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      const cell = 230.0;
      const cols = 4;
      final rows = (kStampPresets.length / cols).ceil();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(Rect.fromLTWH(0, 0, cols * cell, rows * cell), Paint()..color = Colors.white);
      for (var i = 0; i < kStampPresets.length; i++) {
        final s = kStampPresets[i].build();
        final box = s.boxSize;
        final w = cell - 30, h = w * box.h / box.w;
        c.save();
        c.translate((i % cols) * cell + 15, (i ~/ cols) * cell + (cell - h) / 2 - 8);
        StampPainter(s).paint(c, Size(w, h));
        c.restore();
      }
      var img = await rec.endRecording().toImage((cols * cell).round(), (rows * cell).round());
      dumpFile('cachets.png', (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      img.dispose();

      const sc = 3;
      final rec2 = ui.PictureRecorder();
      final c2 = Canvas(rec2);
      const cw = 330.0, ch = 220.0;
      final rows2 = (kSignaturePresets.length / sc).ceil();
      c2.drawRect(Rect.fromLTWH(0, 0, sc * cw, rows2 * ch), Paint()..color = Colors.white);
      for (var i = 0; i < kSignaturePresets.length; i++) {
        final s = SignatureSpec(name: 'Nom Prénom', role: 'Directeur général', date: '10/12/2026', strokes: [
          [for (var k = 0; k <= 30; k++) Offset(40 + k * 10.0, 80 + 40 * (k.isEven ? 1 : -1) * (1 - k / 40))]
        ]);
        kSignaturePresets[i].applyTo(s);
        final w = cw - 40, h = w * s.totalHeight / SignatureSpec.areaW;
        c2.save();
        c2.translate((i % sc) * cw + 20, (i ~/ sc) * ch + 12);
        SignaturePainter(s).paint(c2, Size(w, h));
        c2.restore();
      }
      img = await rec2.endRecording().toImage((sc * cw).round(), (rows2 * ch).round());
      dumpFile('signatures.png', (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      img.dispose();
    });
  });
}
