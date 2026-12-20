import 'dart:typed_data';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../engine/model.dart';
import 'docx_import.dart';

/// Importe le texte d'un PDF pour le rendre modifiable.
///
/// Un PDF ne contient pas de vrais paragraphes : le texte est reconstitué ligne par
/// ligne (paragraphes, titres, listes, centrage). Les images, cadres et cachets du PDF
/// ne sont pas repris. Un PDF scanné (une photo de page) n'a pas de texte : il ne peut
/// pas être importé sans reconnaissance de caractères.
ImportResult importPdf(Uint8List bytes) {
  PdfDocument? pdf;
  try {
    pdf = PdfDocument(inputBytes: bytes);
  } catch (_) {
    throw ImportException('Ce PDF est illisible ou protégé par un mot de passe.');
  }
  try {
    final extractor = PdfTextExtractor(pdf);
    final lines = extractor.extractTextLines();
    final textLines = [
      for (final l in lines)
        if (l.text.trim().isNotEmpty) l
    ];
    if (textLines.isEmpty) {
      throw ImportException('Ce PDF ne contient pas de texte : c’est probablement un document scanné (une photo). Il ne peut pas être modifié tel quel. Demandez la version Word du contrat ou recopiez son texte.');
    }
    final blocks = <Block>[];
    final pageCount = pdf.pages.count;

    final bullet = RegExp(r'^\s*([-•–▪●■◦*]|\d{1,2}[.)])\s+');
    final article = RegExp(r'^(article|chapitre|titre|section)\s+[\dIVXLC]+', caseSensitive: false);

    Paragraph? cur;
    TextLine? prev;
    double bodySize = 11;
    // taille de texte courante la plus fréquente
    final sizes = <int, int>{};
    for (final l in textLines) {
      sizes.update(l.fontSize.round(), (v) => v + l.text.length, ifAbsent: () => l.text.length);
    }
    if (sizes.isNotEmpty) bodySize = (sizes.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key.toDouble();

    bool isBold(TextLine l) => l.fontName.toLowerCase().contains('bold');

    void flush() {
      if (cur != null && cur!.text.trim().isNotEmpty) blocks.add(cur!);
      cur = null;
    }

    for (final l in textLines) {
      final t = l.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final size = l.fontSize.clamp(7, 60).toDouble();
      final pageW = pdf.pages[l.pageIndex.clamp(0, pageCount - 1)].getClientSize().width;
      final centered = (((l.bounds.left + l.bounds.right) / 2) - pageW / 2).abs() < pageW * 0.04 && l.bounds.width < pageW * 0.7;
      final big = size >= bodySize + 3;
      final shortBold = isBold(l) && t.length < 90 && (article.hasMatch(t) || t == t.toUpperCase() || centered);
      final isHeading = big || shortBold;
      final isBullet = bullet.hasMatch(t);
      final newPage = prev != null && l.pageIndex != prev.pageIndex;
      final gap = prev == null || newPage ? 999.0 : l.bounds.top - prev.bounds.bottom;
      final startsNew = prev == null ||
          isHeading ||
          isBullet ||
          cur == null ||
          cur!.preset != ParaPreset.normal ||
          gap > size * 0.9 ||
          (RegExp(r'[.:;!?»)]$').hasMatch(prev.text.trim()) && RegExp(r'^[A-ZÀ-Ý«"]').hasMatch(t) && l.bounds.left > prev.bounds.left + 6);
      if (startsNew) {
        flush();
        final p = Paragraph(runs: [], spaceAfter: 6);
        if (centered) p.align = ParaAlign.center;
        if (isBullet) {
          p.list = ListKind.bullet;
        }
        cur = p;
        cur!.runs.add(TextRun(isBullet ? t.replaceFirst(bullet, '') : t,
            CharStyle(size: isHeading ? size.clamp(12, 28).toDouble() : bodySize.clamp(9, 14).toDouble(), bold: isBold(l))));
        if (isHeading) {
          cur!.applyPreset(big && size >= bodySize + 7 ? ParaPreset.title : (size >= bodySize + 3 ? ParaPreset.heading1 : ParaPreset.heading2));
        }
      } else {
        final last = cur!.runs.last;
        cur!.runs.add(TextRun(' $t', last.style));
      }
      prev = l;
    }
    flush();
    if (blocks.isEmpty) blocks.add(Paragraph());
    final model = DocModel(blocks: blocks);
    return ImportResult(model, warnings: [
      'PDF importé comme texte modifiable : vérifiez les paragraphes et réinsérez logo, cachets et signatures.',
    ]);
  } finally {
    pdf.dispose();
  }
}
