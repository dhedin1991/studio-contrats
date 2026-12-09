import 'dart:convert';
import 'dart:ui' show Offset;

import 'elements.dart';

/// Bloc de signature : tracé manuscrit (ou image importée) + ligne, nom, fonction, date.
/// Coordonnées dans une zone de signature de 400 × 150.
class SignatureSpec {
  SignatureSpec({
    List<List<Offset>>? strokes,
    this.colorValue = 0xFF14283F,
    this.thickness = 3,
    this.name = '',
    this.role = '',
    this.date = '',
    this.showLine = true,
    this.imageAssetId,
    this.opacity = 1,
    this.header = '',
    this.frame = false,
    this.dotted = false,
  }) : strokes = strokes ?? [];

  static const areaW = 400.0;
  static const areaH = 150.0;

  final List<List<Offset>> strokes;
  int colorValue;
  double thickness;
  String name;
  String role;
  String date;
  bool showLine;
  String? imageAssetId; // signature importée (au lieu d'un tracé)
  double opacity;

  /// Mention au-dessus de la zone de signature (« Lu et approuvé… », « Pour la société »…).
  String header;

  /// Cadre autour du bloc.
  bool frame;

  /// Ligne de signature en pointillés.
  bool dotted;

  double get headerHeight => header.trim().isEmpty ? 0 : 28;

  int get textLines => (name.trim().isEmpty ? 0 : 1) + (role.trim().isEmpty ? 0 : 1) + (date.trim().isEmpty ? 0 : 1);

  /// Hauteur totale de l'image produite.
  double get totalHeight => areaH + headerHeight + (showLine || textLines > 0 ? 12 : 0) + textLines * 24 + (textLines > 0 ? 4 : 0);

  bool get hasInk => strokes.any((s) => s.isNotEmpty) || imageAssetId != null;

  SignatureSpec copy() => SignatureSpec(
        strokes: [for (final s in strokes) [...s]],
        colorValue: colorValue,
        thickness: thickness,
        name: name,
        role: role,
        date: date,
        showLine: showLine,
        imageAssetId: imageAssetId,
        opacity: opacity,
        header: header,
        frame: frame,
        dotted: dotted,
      );

  String encode() => jsonEncode({
        'c': colorValue,
        't': thickness,
        'n': name,
        'r': role,
        'd': date,
        'l': showLine,
        'o': opacity,
        if (header.isNotEmpty) 'h': header,
        if (frame) 'f': true,
        if (dotted) 'dt': true,
        if (imageAssetId != null) 'i': imageAssetId,
        's': [
          for (final s in strokes) [for (final p in s) [double.parse(p.dx.toStringAsFixed(1)), double.parse(p.dy.toStringAsFixed(1))]]
        ],
      });

  factory SignatureSpec.decode(String src) {
    final j = (jsonDecode(src) as Map).cast<String, Object?>();
    return SignatureSpec(
      colorValue: (j['c'] as int?) ?? 0xFF14283F,
      thickness: ((j['t'] as num?) ?? 3).toDouble(),
      name: (j['n'] as String?) ?? '',
      role: (j['r'] as String?) ?? '',
      date: (j['d'] as String?) ?? '',
      showLine: (j['l'] as bool?) ?? true,
      opacity: ((j['o'] as num?) ?? 1).toDouble(),
      imageAssetId: j['i'] as String?,
      header: (j['h'] as String?) ?? '',
      frame: (j['f'] as bool?) ?? false,
      dotted: (j['dt'] as bool?) ?? false,
      strokes: [
        for (final s in (j['s'] as List? ?? const []))
          [for (final p in (s as List)) Offset(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble())]
      ],
    );
  }
}

/// Dispositions prédéfinies de blocs de signature sur la page.
enum SignatureLayout { bottomRight, bottomLeft, center, sideBySide, three }

extension SignatureLayoutInfo on SignatureLayout {
  String get label => switch (this) {
        SignatureLayout.bottomRight => 'Une signature en bas à droite',
        SignatureLayout.bottomLeft => 'Une signature en bas à gauche',
        SignatureLayout.center => 'Une signature au centre',
        SignatureLayout.sideBySide => 'Deux signatures côte à côte',
        SignatureLayout.three => 'Trois signataires sur la page',
      };

  List<Slot> get slots => switch (this) {
        SignatureLayout.bottomRight => [Slot.bottomRight],
        SignatureLayout.bottomLeft => [Slot.bottomLeft],
        SignatureLayout.center => [Slot.bottomCenter],
        SignatureLayout.sideBySide => [Slot.bottomLeft, Slot.bottomRight],
        SignatureLayout.three => [Slot.bottomLeft, Slot.bottomCenter, Slot.bottomRight],
      };

  double get width => switch (this) {
        SignatureLayout.three => 140,
        _ => 170,
      };

  List<String> get slotNames => switch (this) {
        SignatureLayout.sideBySide => ['Gauche', 'Droite'],
        SignatureLayout.three => ['Gauche', 'Centre', 'Droite'],
        _ => ['Signature'],
      };
}
