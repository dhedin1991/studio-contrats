import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_import.dart';
import 'package:studio_contrats/export/docx_export.dart';

void main() {
  test('barré et surlignage : sauvegarde et relecture', () {
    final s = const CharStyle().copyWith(strike: true, highlight: 0xFFFFF176);
    final back = CharStyle.fromJson(s.toJson());
    expect(back, s);
    expect(back.strike, isTrue);
    expect(back.highlight, 0xFFFFF176);
    expect(const CharStyle() == const CharStyle().copyWith(strike: false), isTrue);
    expect(const CharStyle().toJson().containsKey('x'), isFalse);
  });

  test('aperçu : décoration barrée et fond de surlignage', () {
    final ts = toTextStyle(const CharStyle().copyWith(strike: true, underline: true, highlight: 0xFFA5D6A7));
    expect(ts.decoration!.contains(TextDecoration.lineThrough), isTrue);
    expect(ts.decoration!.contains(TextDecoration.underline), isTrue);
    expect(ts.backgroundColor, const Color(0xFFA5D6A7));
    expect(toTextStyle(const CharStyle()).backgroundColor, isNull);
  });

  test('document : le formatage survit à l’enregistrement', () {
    final m = DocModel(blocks: [Paragraph(runs: [TextRun('Ancien prix', const CharStyle().copyWith(strike: true)), TextRun(' à retenir', const CharStyle().copyWith(highlight: 0xFFF48FB1))])]);
    final back = DocModel.fromJsonString(m.toJsonString());
    final p = back.blocks.first as Paragraph;
    expect(p.runs.first.style.strike, isTrue);
    expect(p.runs.last.style.highlight, 0xFFF48FB1);
  });

  test('Word : barré et surlignage font l’aller-retour', () async {
    final m = DocModel(blocks: [
      Paragraph(runs: [
        const TextRun('Prix ', CharStyle()),
        TextRun('barré', const CharStyle().copyWith(strike: true)),
        TextRun(' surligné', const CharStyle().copyWith(highlight: 0xFFFFF176)),
      ])
    ]);
    final bytes = await DocxExporter().build(m, const <String, Uint8List>{});
    final r = importDocx(bytes).model.blocks.whereType<Paragraph>().firstWhere((p) => p.text.contains('Prix'));
    expect(r.runs.any((x) => x.text.contains('barré') && x.style.strike), isTrue);
    expect(r.runs.any((x) => x.text.contains('surligné') && x.style.highlight == 0xFFFFF176), isTrue);
    expect(r.runs.where((x) => x.text.contains('Prix')).every((x) => !x.style.strike && x.style.highlight == 0), isTrue);
  });
}
