import 'dart:convert';
import 'dart:math' as math;

/// Forme du cachet.
enum StampShape { circle, oval, rect, square, rounded }

extension StampShapeInfo on StampShape {
  String get label => switch (this) {
        StampShape.circle => 'Circulaire',
        StampShape.oval => 'Ovale',
        StampShape.rect => 'Rectangulaire',
        StampShape.square => 'Carré',
        StampShape.rounded => 'Rectangle arrondi',
      };

  /// Rapport largeur/hauteur par défaut.
  double get aspect => switch (this) {
        StampShape.circle || StampShape.square => 1,
        StampShape.oval => 1.5,
        StampShape.rect || StampShape.rounded => 1.6,
      };
}

/// Disposition d'une ligne de texte.
enum TextMode { straight, arcTop, arcBottom }

extension TextModeInfo on TextMode {
  String get label => switch (this) {
        TextMode.straight => 'Droit',
        TextMode.arcTop => 'Arc en haut',
        TextMode.arcBottom => 'Arc en bas',
      };
}

class StampText {
  StampText({
    this.text = 'TEXTE',
    this.size = 18,
    this.spacing = 1,
    this.mode = TextMode.straight,
    this.dy = 0,
    this.bold = true,
    this.rotation = 0,
  });

  String text;
  double size; // points (cachet de 200 de large)
  double spacing; // espacement des caractères
  TextMode mode;
  double dy; // décalage vertical (droit) ou du rayon (arc), en unités de cachet
  bool bold;
  double rotation; // degrés

  StampText copy() => StampText(
      text: text, size: size, spacing: spacing, mode: mode, dy: dy, bold: bold, rotation: rotation);

  Map<String, Object?> toJson() => {
        't': text,
        's': size,
        'sp': spacing,
        'm': mode.name,
        'dy': dy,
        'b': bold,
        'r': rotation,
      };

  factory StampText.fromJson(Map<String, Object?> j) => StampText(
        text: (j['t'] as String?) ?? '',
        size: ((j['s'] as num?) ?? 18).toDouble(),
        spacing: ((j['sp'] as num?) ?? 1).toDouble(),
        mode: TextMode.values.firstWhere((m) => m.name == j['m'], orElse: () => TextMode.straight),
        dy: ((j['dy'] as num?) ?? 0).toDouble(),
        bold: (j['b'] as bool?) ?? true,
        rotation: ((j['r'] as num?) ?? 0).toDouble(),
      );
}

/// Dessin complet d'un cachet. Les coordonnées sont relatives à un cachet de 200 unités de large.
class StampSpec {
  StampSpec({
    this.shape = StampShape.circle,
    this.colorValue = 0xFF1F3A93,
    this.border = 4,
    this.doubleBorder = true,
    this.opacity = 1,
    this.rotation = 0,
    this.logoAssetId,
    this.logoScale = 0.35,
    this.fill = false,
    this.aspect,
    List<StampText>? texts,
  }) : texts = texts ?? [];

  StampShape shape;
  int colorValue;
  double border; // épaisseur du contour
  bool doubleBorder;
  double opacity;
  double rotation; // degrés (orientation de l'ensemble)
  String? logoAssetId;
  double logoScale; // part de la largeur
  bool fill; // fond légèrement teinté
  double? aspect; // largeur/hauteur ; sinon celui de la forme
  List<StampText> texts;

  double get ratio => (shape == StampShape.circle || shape == StampShape.square)
      ? 1
      : (aspect ?? shape.aspect).clamp(0.5, 3.0);

  /// Taille du cachet à plat (sans orientation).
  ({double w, double h}) get flatSize => (w: baseWidth, h: baseWidth / ratio);

  /// Boîte englobante une fois orienté.
  ({double w, double h}) get boxSize {
    final f = flatSize;
    final a = rotation * math.pi / 180;
    final c = math.cos(a).abs(), s = math.sin(a).abs();
    return (w: f.w * c + f.h * s, h: f.w * s + f.h * c);
  }

  static const baseWidth = 200.0;

  StampSpec copy() => StampSpec(
        shape: shape,
        colorValue: colorValue,
        border: border,
        doubleBorder: doubleBorder,
        opacity: opacity,
        rotation: rotation,
        logoAssetId: logoAssetId,
        logoScale: logoScale,
        fill: fill,
        aspect: aspect,
        texts: [for (final t in texts) t.copy()],
      );

  String encode() => jsonEncode({
        'sh': shape.name,
        'c': colorValue,
        'b': border,
        'db': doubleBorder,
        'o': opacity,
        'r': rotation,
        if (logoAssetId != null) 'l': logoAssetId,
        'ls': logoScale,
        'f': fill,
        if (aspect != null) 'a': aspect,
        'tx': [for (final t in texts) t.toJson()],
      });

  factory StampSpec.decode(String s) {
    final j = (jsonDecode(s) as Map).cast<String, Object?>();
    return StampSpec(
      shape: StampShape.values.firstWhere((v) => v.name == j['sh'], orElse: () => StampShape.circle),
      colorValue: (j['c'] as int?) ?? 0xFF1F3A93,
      border: ((j['b'] as num?) ?? 4).toDouble(),
      doubleBorder: (j['db'] as bool?) ?? true,
      opacity: ((j['o'] as num?) ?? 1).toDouble(),
      rotation: ((j['r'] as num?) ?? 0).toDouble(),
      logoAssetId: j['l'] as String?,
      logoScale: ((j['ls'] as num?) ?? 0.35).toDouble(),
      fill: (j['f'] as bool?) ?? false,
      aspect: (j['a'] as num?)?.toDouble(),
      texts: [
        for (final t in (j['tx'] as List? ?? const []))
          StampText.fromJson((t as Map).cast<String, Object?>())
      ],
    );
  }

  /// Modèle de départ : cachet circulaire d'entreprise.
  factory StampSpec.starter() => StampSpec(texts: [
        StampText(text: 'MON ENTREPRISE', size: 20, spacing: 2, mode: TextMode.arcTop),
        StampText(text: 'VOTRE VILLE · PAYS', size: 15, spacing: 2, mode: TextMode.arcBottom),
        StampText(text: 'DIRECTION', size: 18, mode: TextMode.straight),
      ]);
}
