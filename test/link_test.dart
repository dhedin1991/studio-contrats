import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/export/docx_export.dart';
import 'package:studio_contrats/export/docx_import.dart';

void main() {
  test('adresses : ajout automatique de https:// ou mailto:, refus des adresses invalides', () {
    expect(normalizeLink('exemple.fr'), 'https://exemple.fr');
    expect(normalizeLink('www.exemple.fr/page?a=1'), 'https://www.exemple.fr/page?a=1');
    expect(normalizeLink('https://exemple.fr'), 'https://exemple.fr');
    expect(normalizeLink('nom@exemple.fr'), 'mailto:nom@exemple.fr');
    expect(normalizeLink('mailto:nom@exemple.fr'), 'mailto:nom@exemple.fr');
    expect(normalizeLink('deux mots'), isNull);
    expect(normalizeLink(''), isNull);
    expect(normalizeLink('pasuneadresse'), isNull);
  });

  test('le lien est enregistré avec le texte et peut être retiré', () {
    final s = const CharStyle().copyWith(link: 'https://exemple.fr', color: kLinkColor, underline: true);
    expect(CharStyle.fromJson(s.toJson()).link, 'https://exemple.fr');
    expect(s == const CharStyle(), isFalse);
    final off = s.copyWith(clearLink: true, color: 0xFF000000, underline: false);
    expect(off, const CharStyle());
    expect(off.toJson().containsKey('l'), isFalse);
  });

  test('Word : le lien est écrit puis relu avec son adresse', () async {
    final m = DocModel(blocks: [
      Paragraph(runs: [
        const TextRun('Voir ', CharStyle()),
        TextRun('notre site', const CharStyle().copyWith(link: 'https://exemple.fr/a?x=1&y=2', color: kLinkColor, underline: true)),
        const TextRun(' pour plus.', CharStyle()),
      ])
    ]);
    final bytes = await DocxExporter().build(m, const <String, Uint8List>{});
    final back = importDocx(bytes).model.blocks.whereType<Paragraph>().firstWhere((p) => p.text.contains('Voir'));
    final linked = back.runs.where((r) => r.style.link != null).toList();
    expect(linked.map((r) => r.text).join(), 'notre site');
    expect(linked.first.style.link, 'https://exemple.fr/a?x=1&y=2');
    expect(back.runs.where((r) => r.text.contains('Voir')).every((r) => r.style.link == null), isTrue);
  });
}
