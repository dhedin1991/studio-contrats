import 'package:flutter/material.dart';

/// Palette d'un thème de l'interface. Chaque thème a été vérifié pour un contraste lisible.
class AppPalette {
  const AppPalette({
    required this.id,
    required this.name,
    required this.dark,
    required this.bg,
    required this.surface,
    required this.panel,
    required this.border,
    required this.text,
    required this.muted,
    required this.primary,
    required this.accent,
  });

  final String id;
  final String name;
  final bool dark;
  final Color bg;
  final Color surface;
  final Color panel;
  final Color border;
  final Color text;
  final Color muted;
  final Color primary;
  final Color accent;
}

const kDefaultThemeId = 'terminal';

const kPalettes = <AppPalette>[
  AppPalette(id: 'terminal', name: 'Terminal', dark: true, bg: Color(0xFF0D121A), surface: Color(0xFF131A24), panel: Color(0xFF171F2B), border: Color(0xFF222C3A), text: Color(0xFFE6EAF0), muted: Color(0xFF8A97A8), primary: Color(0xFF4C8DFF), accent: Color(0xFFC9A24B)),
  AppPalette(id: 'ardoise', name: 'Ardoise', dark: true, bg: Color(0xFF121212), surface: Color(0xFF1A1A1A), panel: Color(0xFF222222), border: Color(0xFF303030), text: Color(0xFFECECEC), muted: Color(0xFF9A9A9A), primary: Color(0xFF7AA2F7), accent: Color(0xFFE0AF68)),
  AppPalette(id: 'minuit', name: 'Minuit', dark: true, bg: Color(0xFF0A1020), surface: Color(0xFF101830), panel: Color(0xFF15203D), border: Color(0xFF24325A), text: Color(0xFFE8EEFF), muted: Color(0xFF93A3CC), primary: Color(0xFF5B8CFF), accent: Color(0xFF7DD3FC)),
  AppPalette(id: 'foret', name: 'Forêt', dark: true, bg: Color(0xFF0C1511), surface: Color(0xFF12201A), panel: Color(0xFF172A21), border: Color(0xFF24382C), text: Color(0xFFE6F1EA), muted: Color(0xFF8FA89A), primary: Color(0xFF3DBE8B), accent: Color(0xFFD4C26A)),
  AppPalette(id: 'bordeaux', name: 'Bordeaux', dark: true, bg: Color(0xFF170B0F), surface: Color(0xFF211217), panel: Color(0xFF2A171D), border: Color(0xFF40232C), text: Color(0xFFF3E8EA), muted: Color(0xFFB3979D), primary: Color(0xFFE5636F), accent: Color(0xFFE6B450)),
  AppPalette(id: 'violet', name: 'Violet nuit', dark: true, bg: Color(0xFF120D1C), surface: Color(0xFF1A1328), panel: Color(0xFF221A33), border: Color(0xFF35294F), text: Color(0xFFEEE8F8), muted: Color(0xFFA89BC4), primary: Color(0xFFA78BFA), accent: Color(0xFFF0ABFC)),
  AppPalette(id: 'ambre', name: 'Ambre', dark: true, bg: Color(0xFF14110A), surface: Color(0xFF1D1910), panel: Color(0xFF262015), border: Color(0xFF3B3220), text: Color(0xFFF4EEDC), muted: Color(0xFFAD9F7F), primary: Color(0xFFF2A93B), accent: Color(0xFF5EC2D9)),
  AppPalette(id: 'ocean', name: 'Océan', dark: true, bg: Color(0xFF08161A), surface: Color(0xFF0E2127), panel: Color(0xFF132A31), border: Color(0xFF1F3E48), text: Color(0xFFE3F3F6), muted: Color(0xFF8DB1BA), primary: Color(0xFF22B8CF), accent: Color(0xFFF59E6B)),
  AppPalette(id: 'classique', name: 'Clair classique', dark: false, bg: Color(0xFFF4F6F9), surface: Color(0xFFFFFFFF), panel: Color(0xFFEEF1F6), border: Color(0xFFD5DBE5), text: Color(0xFF141B26), muted: Color(0xFF5A6678), primary: Color(0xFF1F5FD6), accent: Color(0xFFA8842C)),
  AppPalette(id: 'papier', name: 'Papier', dark: false, bg: Color(0xFFF6F1E7), surface: Color(0xFFFFFCF5), panel: Color(0xFFEFE8D8), border: Color(0xFFDCD2BC), text: Color(0xFF2A241A), muted: Color(0xFF6B604C), primary: Color(0xFFB45309), accent: Color(0xFF1F5FD6)),
  AppPalette(id: 'menthe', name: 'Menthe', dark: false, bg: Color(0xFFEEF6F1), surface: Color(0xFFFFFFFF), panel: Color(0xFFE3F0E8), border: Color(0xFFC6DDCF), text: Color(0xFF12241A), muted: Color(0xFF4F6B5B), primary: Color(0xFF1E8449), accent: Color(0xFFB7791F)),
  AppPalette(id: 'rose', name: 'Rose poudré', dark: false, bg: Color(0xFFF8EFF1), surface: Color(0xFFFFFFFF), panel: Color(0xFFF3E3E7), border: Color(0xFFE3CBD2), text: Color(0xFF2A1519), muted: Color(0xFF76545C), primary: Color(0xFFC2415A), accent: Color(0xFF7C5CBF)),
  AppPalette(id: 'pierre', name: 'Gris pierre', dark: false, bg: Color(0xFFECEEF0), surface: Color(0xFFF8F9FA), panel: Color(0xFFE1E4E8), border: Color(0xFFC9CED4), text: Color(0xFF1B1F24), muted: Color(0xFF556070), primary: Color(0xFF2F5DD0), accent: Color(0xFF8A6D1E)),
];

/// Thème par identifiant ; les anciennes valeurs (« dark », « light ») sont converties.
AppPalette paletteById(String? id) {
  for (final p in kPalettes) {
    if (p.id == id) return p;
  }
  if (id == 'light') return kPalettes.firstWhere((p) => p.id == 'classique');
  return kPalettes.first;
}

/// Couleur de texte (blanc ou noir) la plus lisible sur [c].
Color onColorFor(Color c) {
  final l = c.computeLuminance();
  final withWhite = 1.05 / (l + 0.05);
  final withBlack = (l + 0.05) / 0.05;
  return withWhite >= withBlack ? Colors.white : Colors.black;
}

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
