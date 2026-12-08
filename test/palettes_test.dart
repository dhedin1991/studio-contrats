import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/core/theme/palettes.dart';

void main() {
  test('au moins 10 thèmes, identifiants uniques', () {
    expect(kPalettes.length, greaterThanOrEqualTo(10));
    expect(kPalettes.map((p) => p.id).toSet().length, kPalettes.length);
  });

  test('contraste lisible pour chaque thème', () {
    for (final p in kPalettes) {
      expect(contrastRatio(p.text, p.bg), greaterThanOrEqualTo(7), reason: p.id);
      expect(contrastRatio(p.text, p.panel), greaterThanOrEqualTo(7), reason: p.id);
      expect(contrastRatio(p.muted, p.panel), greaterThanOrEqualTo(4.5), reason: p.id);
      expect(contrastRatio(p.primary, p.bg), greaterThanOrEqualTo(3), reason: p.id);
    }
  });

  test('identifiant inconnu : thème par défaut ; ancien « light » : classique', () {
    expect(paletteById('???').id, kDefaultThemeId);
    expect(paletteById('light').id, 'classique');
  });
}
