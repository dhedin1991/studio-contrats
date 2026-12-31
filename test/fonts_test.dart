import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/pdf_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('10 polices proposées, dont les six polices professionnelles', () {
    expect(kFonts.length, 10);
    expect(kFonts.keys, containsAll(['Lora', 'EBGaramond', 'PlayfairDisplay', 'Montserrat', 'OpenSans', 'LibreBaskerville']));
  });

  for (final font in kFonts.keys) {
    test('police $font : PDF avec les quatre graisses, Word avec le bon nom de police', () async {
      const text = '« Contrat de prêt » — 10 000 € versés été 2027';
      final m = DocModel(blocks: [
        for (final (b, i) in [(false, false), (true, false), (false, true), (true, true)])
          Paragraph(runs: [TextRun(text, CharStyle(font: font, bold: b, italic: i))]),
      ]);
      final pdf = await PdfExporter().build(m, const {});
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(pdf.length, greaterThan(5000));
      final l = paginate(m);
      expect(l.pageCount, 1);
      final docx = await DocxExporter().build(m, const {});
      final xml = utf8.decode(ZipDecoder().decodeBytes(docx).findFile('word/document.xml')!.content as List<int>);
      final word = {
        'Carlito': 'Calibri',
        'Caladea': 'Cambria',
        'LiberationSans': 'Arial',
        'LiberationSerif': 'Times New Roman',
        'Lora': 'Lora',
        'EBGaramond': 'EB Garamond',
        'PlayfairDisplay': 'Playfair Display',
        'Montserrat': 'Montserrat',
        'OpenSans': 'Open Sans',
        'LibreBaskerville': 'Libre Baskerville',
      }[font]!;
      expect(xml, contains('w:ascii="$word"'));
    });
  }
}
