import 'model.dart';

/// Palette de couleurs d'un design de page.
class DesignPalette {
  const DesignPalette(this.id, this.name, this.primary, this.accent);

  final String id;
  final String name;
  final int primary;
  final int accent;
}

const kPalettes = <DesignPalette>[
  DesignPalette('marine', 'Bleu marine et or', 0xFF14283F, 0xFFB8923A),
  DesignPalette('bordeaux', 'Bordeaux et or', 0xFF5C1A2B, 0xFFB8923A),
  DesignPalette('emeraude', 'Vert émeraude et or', 0xFF0F4D3A, 0xFFC9A24B),
  DesignPalette('anthracite', 'Anthracite et cuivre', 0xFF2B2F36, 0xFFB9722F),
  DesignPalette('royal', 'Bleu royal et argent', 0xFF1F4FA3, 0xFF8A94A6),
  DesignPalette('violet', 'Violet et or', 0xFF4B2A7B, 0xFFC9A24B),
  DesignPalette('ardoise', 'Ardoise et ciel', 0xFF1E293B, 0xFF38BDF8),
  DesignPalette('ocean', 'Océan et turquoise', 0xFF0B3C5D, 0xFF1CA7A1),
  DesignPalette('terracotta', 'Terre cuite et sable', 0xFF7A2E1D, 0xFFE0A458),
  DesignPalette('sauge', 'Sauge et ambre', 0xFF2F4F4F, 0xFFE8B04B),
  DesignPalette('nuit', 'Nuit et indigo', 0xFF111827, 0xFF6366F1),
  DesignPalette('corail', 'Graphite et corail', 0xFF1F2937, 0xFFF2545B),
];

DesignPalette paletteById(String id) =>
    kPalettes.firstWhere((p) => p.id == id, orElse: () => kPalettes.first);

/// Style de page : cadre, bandeaux, polices, marges et mise en forme des titres.
class DocDesign {
  const DocDesign(this.id, this.name, this.description,
      {required this.bodyFont,
      required this.headingFont,
      this.marginTop = 64,
      this.marginBottom = 64,
      this.marginLeft = 72,
      this.marginRight = 72,
      this.titleSize = 22,
      this.articleSize = 12,
      this.headerTop = 24});

  final String id;
  final String name;
  final String description;
  final String bodyFont;
  final String headingFont;
  final double marginTop, marginBottom, marginLeft, marginRight;
  final double titleSize;
  final double articleSize;
  final double headerTop;
}

const kNoDesign = 'aucun';

const kDesigns = <DocDesign>[
  DocDesign('prestige', 'Prestige', 'Double cadre et ornements d’angle, sobre et solennel.',
      bodyFont: 'Caladea', headingFont: 'Caladea', marginTop: 78, marginBottom: 78, marginLeft: 86, marginRight: 86, titleSize: 22, headerTop: 46),
  DocDesign('institution', 'Institution', 'Bandeau vertical à gauche, esprit banque et administration.',
      bodyFont: 'Carlito', headingFont: 'Carlito', marginLeft: 92, marginRight: 64),
  DocDesign('moderne', 'Moderne', 'Grand bandeau de couleur en haut et filet en bas.',
      bodyFont: 'Carlito', headingFont: 'Carlito', marginTop: 84, titleSize: 24, headerTop: 44),
  DocDesign('classique', 'Classique', 'Un cadre fin autour de la page, polices à empattements.',
      bodyFont: 'LiberationSerif', headingFont: 'LiberationSerif', marginTop: 76, marginBottom: 72, marginLeft: 82, marginRight: 82, headerTop: 48),
  DocDesign('elegance', 'Élégance', 'Doubles filets en haut et en bas, ornement central.',
      bodyFont: 'Caladea', headingFont: 'Caladea', marginTop: 78, marginBottom: 78, headerTop: 46),
  DocDesign('notarial', 'Notarial', 'Marges tracées de chaque côté, comme un acte officiel.',
      bodyFont: 'LiberationSerif', headingFont: 'LiberationSerif', marginLeft: 86, marginRight: 86, headerTop: 50),
  DocDesign('corporate', 'Entreprise', 'Bloc de couleur en angle et bande en pied de page.',
      bodyFont: 'Carlito', headingFont: 'Carlito', marginTop: 70, marginBottom: 74),
  DocDesign('horizon', 'Horizon', 'Grand bandeau de couleur et bloc d’accent : très contemporain.',
      bodyFont: 'Carlito', headingFont: 'Carlito', marginTop: 96, marginBottom: 76, marginLeft: 78, marginRight: 78, titleSize: 26, headerTop: 78),
  DocDesign('aurore', 'Aurore', 'Colonne d’accent à gauche et pied de page fin, en sans-serif léger.',
      bodyFont: 'LiberationSans', headingFont: 'LiberationSans', marginTop: 74, marginBottom: 70, marginLeft: 96, marginRight: 70, titleSize: 24),
  DocDesign('ardoise', 'Ardoise', 'Deux barres de couleur en haut et en bas, lignes très nettes.',
      bodyFont: 'Carlito', headingFont: 'Carlito', marginTop: 70, marginBottom: 70, titleSize: 24),
  DocDesign('geometrique', 'Géométrique', 'Carrés de couleur en angle, esprit cabinet de conseil.',
      bodyFont: 'LiberationSans', headingFont: 'LiberationSans', marginTop: 78, marginBottom: 74, titleSize: 23),
  DocDesign('minimal', 'Minimal', 'Une barre d’accent et un filet : épuré et lisible.',
      bodyFont: 'LiberationSans', headingFont: 'LiberationSans', titleSize: 20),
];

DocDesign? designById(String id) {
  for (final d in kDesigns) {
    if (d.id == id) return d;
  }
  return null;
}

/// Design par défaut d'un modèle selon sa catégorie.
String defaultDesignFor(String category) => switch (category) {
      'financement' || 'pret' => 'horizon',
      'travail' => 'ardoise',
      'donation' => 'elegance',
      'commercial' => 'moderne',
      'partenariat' => 'geometrique',
      'prestation' => 'aurore',
      'accord' => 'corporate',
      'administratif' => 'institution',
      _ => 'minimal',
    };

/// Applique un design à tout le document : marges, polices, couleurs des titres.
/// Le texte n'est jamais modifié.
void applyDesign(DocModel m, String designId, String paletteId) {
  m.designId = designId;
  m.designPalette = paletteId;
  final d = designById(designId);
  if (d == null) return;
  final pal = paletteById(paletteId);
  m.setup
    ..marginTop = d.marginTop
    ..marginBottom = d.marginBottom
    ..marginLeft = d.marginLeft
    ..marginRight = d.marginRight;
  final known = <int, int>{
    for (final p in kPalettes) p.primary: pal.primary,
    for (final p in kPalettes) p.accent: pal.accent,
  };
  List<TextRun> restyle(List<TextRun> runs, CharStyle Function(CharStyle) f) => [
        for (final r in runs)
          TextRun(r.text, f(r.style.copyWith(color: known[r.style.color] ?? r.style.color)))
      ];
  for (final b in m.blocks) {
    if (b is Paragraph) {
      switch (b.preset) {
        case ParaPreset.title:
          b.runs = restyle(b.runs, (s) => s.copyWith(font: d.headingFont, color: pal.primary, size: d.titleSize, bold: true));
        case ParaPreset.heading1:
          b.runs = restyle(b.runs, (s) => s.copyWith(font: d.headingFont, color: pal.primary, size: d.articleSize + 4));
        case ParaPreset.heading2:
          b.runs = restyle(b.runs, (s) => s.copyWith(font: d.headingFont, color: pal.primary, size: d.articleSize));
        case ParaPreset.heading3:
          b.runs = restyle(b.runs, (s) => s.copyWith(font: d.headingFont, color: pal.accent));
        case ParaPreset.normal:
          b.runs = restyle(b.runs, (s) => s.copyWith(font: d.bodyFont));
      }
    } else if (b is TableBlock) {
      for (final row in b.cells) {
        for (var i = 0; i < row.length; i++) {
          row[i] = restyle(row[i], (s) => s.copyWith(font: d.bodyFont));
        }
      }
    }
  }
  m.footer.colorValue = pal.primary;
  m.header
    ..colorValue = pal.primary
    ..topOffset = d.headerTop;
}
