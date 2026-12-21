import 'stamp.dart';

/// Modèle de cachet prêt à personnaliser : forme, bordures, couleur et textes d'exemple à remplacer.
class StampPreset {
  const StampPreset(this.id, this.name, this.build);

  final String id;
  final String name;
  final StampSpec Function() build;
}

const _blue = 0xFF1F3A93;
const _red = 0xFFB3202A;
const _black = 0xFF222222;
const _green = 0xFF1E6B3A;
const _violet = 0xFF5B2A86;

StampText _t(String text, double size,
        {TextMode mode = TextMode.straight, double dy = 0, double spacing = 1, bool bold = true, double rotation = 0}) =>
    StampText(text: text, size: size, mode: mode, dy: dy, spacing: spacing, bold: bold, rotation: rotation);

final List<StampPreset> kStampPresets = [
  StampPreset('rond-officiel', 'Rond officiel', () => StampSpec(shape: StampShape.circle, colorValue: _blue, texts: [
        _t('NOM DE L’ENTREPRISE', 17, mode: TextMode.arcTop, spacing: 2),
        _t('VILLE · PAYS', 15, mode: TextMode.arcBottom, spacing: 3),
        _t('DIRECTION', 20, dy: -8),
        _t('SIRET 000 000 000 00018', 12, dy: 14, bold: false),
      ])),
  StampPreset('rond-logo', 'Rond avec logo', () => StampSpec(shape: StampShape.circle, colorValue: _black, logoScale: 0.4, texts: [
        _t('NOM DE L’ENTREPRISE', 16, mode: TextMode.arcTop, spacing: 2),
        _t('VILLE · PAYS', 14, mode: TextMode.arcBottom, spacing: 3),
      ])),
  StampPreset('rond-simple', 'Rond sobre', () => StampSpec(shape: StampShape.circle, colorValue: _blue, doubleBorder: false, border: 3, texts: [
        _t('VOTRE ENTREPRISE', 20, dy: -14),
        _t('Siège social', 13, dy: 10, bold: false),
        _t('Ville', 13, dy: 28, bold: false),
      ])),
  StampPreset('rond-teinte', 'Rond bordeaux teinté', () => StampSpec(shape: StampShape.circle, colorValue: _red, fill: true, texts: [
        _t('NOM DE L’ENTREPRISE', 17, mode: TextMode.arcTop, spacing: 2),
        _t('• ORIGINAL •', 14, mode: TextMode.arcBottom, spacing: 3),
        _t('SERVICE', 20, dy: -6),
        _t('Juridique', 14, dy: 16, bold: false),
      ])),
  StampPreset('ovale-entreprise', 'Ovale entreprise', () => StampSpec(shape: StampShape.oval, colorValue: _blue, texts: [
        _t('NOM ENTREPRISE', 16, dy: -22),
        _t('Activité principale', 13, dy: -4, bold: false),
        _t('Adresse — Ville', 12, dy: 12, bold: false),
        _t('Tél. 00 00 00 00', 12, dy: 28, bold: false),
      ])),
  StampPreset('ovale-accord', 'Ovale « Bon pour accord »', () => StampSpec(shape: StampShape.oval, colorValue: _green, texts: [
        _t('BON POUR ACCORD', 16, dy: -8),
        _t('Date : ../../....', 13, dy: 16, bold: false),
      ])),
  StampPreset('rect-paye', 'PAYÉ', () => StampSpec(shape: StampShape.rect, colorValue: _red, rotation: -10, border: 5, aspect: 2.2, texts: [
        _t('PAYÉ', 34, dy: -4, spacing: 4),
        _t('Le ../../....', 13, dy: 20, bold: false),
      ])),
  StampPreset('rect-approuve', 'APPROUVÉ', () => StampSpec(shape: StampShape.rect, colorValue: _green, rotation: -8, border: 5, aspect: 2.4, texts: [
        _t('APPROUVÉ', 30, spacing: 3),
      ])),
  StampPreset('rect-recu', 'REÇU', () => StampSpec(shape: StampShape.rect, colorValue: _blue, border: 4, aspect: 2.0, texts: [
        _t('REÇU', 30, dy: -18, spacing: 4),
        _t('Le ../../....', 14, dy: 8, bold: false),
        _t('Signature : ______', 12, dy: 26, bold: false),
      ])),
  StampPreset('rect-certifie', 'Certifié conforme', () => StampSpec(shape: StampShape.rounded, colorValue: _violet, aspect: 2.0, texts: [
        _t('CERTIFIÉ CONFORME', 18, dy: -18),
        _t('à l’original', 14, dy: 2, bold: false),
        _t('Le ../../....', 12, dy: 20, bold: false),
      ])),
  StampPreset('rect-original', 'ORIGINAL', () => StampSpec(shape: StampShape.rect, colorValue: _black, border: 4, aspect: 2.6, texts: [
        _t('ORIGINAL', 30, spacing: 5),
      ])),
  StampPreset('rect-copie', 'COPIE', () => StampSpec(shape: StampShape.rect, colorValue: _red, rotation: -14, border: 4, aspect: 2.6, texts: [
        _t('COPIE', 30, spacing: 5),
      ])),
  StampPreset('rect-confidentiel', 'CONFIDENTIEL', () => StampSpec(shape: StampShape.rect, colorValue: _red, border: 5, aspect: 3.0, texts: [
        _t('CONFIDENTIEL', 26, spacing: 3),
      ])),
  StampPreset('carre-admin', 'Carré administratif', () => StampSpec(shape: StampShape.square, colorValue: _blue, texts: [
        _t('NOM DE L’ENTREPRISE', 16, dy: -34),
        _t('Service', 14, dy: -10, bold: false),
        _t('Reçu le ../../....', 14, dy: 14, bold: false),
        _t('N° d’enregistrement', 13, dy: 36, bold: false),
      ])),
  StampPreset('rect-coordonnees', 'Coordonnées', () => StampSpec(shape: StampShape.rounded, colorValue: _black, border: 3, doubleBorder: false, aspect: 1.8, texts: [
        _t('NOM DE L’ENTREPRISE', 17, dy: -34),
        _t('Adresse, ville, pays', 12, dy: -12, bold: false),
        _t('Tél. : 00 00 00 00', 12, dy: 6, bold: false),
        _t('contact@exemple.com', 12, dy: 24, bold: false),
      ])),
  StampPreset('rect-direction', 'Le Directeur', () => StampSpec(shape: StampShape.rect, colorValue: _blue, border: 3, doubleBorder: false, aspect: 2.2, texts: [
        _t('LE DIRECTEUR GÉNÉRAL', 17, dy: -16),
        _t('Nom Prénom', 14, dy: 10, bold: false),
      ])),
];
