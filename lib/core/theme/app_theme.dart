import 'package:flutter/material.dart';

/// Thème premium sobre : bleu nuit + accent bleu, filets fins (esprit MT5 / TradingView).
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme(
    brightness: b,
    primary: dark ? const Color(0xFF4C8DFF) : const Color(0xFF1F5FD6),
    onPrimary: Colors.white,
    secondary: const Color(0xFFC9A24B),
    onSecondary: const Color(0xFF1A1405),
    error: const Color(0xFFE5484D),
    onError: Colors.white,
    surface: dark ? const Color(0xFF131A24) : Colors.white,
    onSurface: dark ? const Color(0xFFE6EAF0) : const Color(0xFF141B26),
    surfaceContainerHighest:
        dark ? const Color(0xFF1B2431) : const Color(0xFFEEF1F6),
    outline: dark ? const Color(0xFF2B3647) : const Color(0xFFD5DBE5),
    outlineVariant: dark ? const Color(0xFF222C3A) : const Color(0xFFE3E8EF),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0D121A) : const Color(0xFFF4F6F9),
    dividerColor: scheme.outlineVariant,
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
  );
}
