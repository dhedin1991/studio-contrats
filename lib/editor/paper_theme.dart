import 'package:flutter/painting.dart';

/// Papier de rédaction sombre : affichage seulement. Le PDF, le Word et l'impression gardent
/// toujours les couleurs réelles du document.
///
/// La luminosité de chaque couleur est inversée (noir → presque blanc, blanc → gris très foncé)
/// en conservant la teinte : un titre bleu marine reste bleu, mais clair. Les images ne sont jamais modifiées.
Color paperColor(Color c) {
  final h = HSLColor.fromColor(c);
  final l = (0.93 - 0.83 * h.lightness).clamp(0.0, 1.0);
  return h.withLightness(l).toColor();
}

/// Fond d'une page en papier sombre.
final Color kPaperDarkBg = paperColor(const Color(0xFFFFFFFF));

/// Couleur de fond de la page selon le mode d'affichage.
Color paperBackground({required bool dark}) => dark ? kPaperDarkBg : const Color(0xFFFFFFFF);
