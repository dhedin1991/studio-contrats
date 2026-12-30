import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/core/theme/palettes.dart';
import 'package:studio_contrats/editor/paper_theme.dart';
import 'package:studio_contrats/engine/layout.dart';
import 'package:studio_contrats/engine/model.dart';

void main() {
  test('papier sombre : noir devient clair, blanc devient foncé, la teinte reste', () {
    expect(HSLColor.fromColor(paperColor(const Color(0xFF000000))).lightness, greaterThan(0.85));
    expect(HSLColor.fromColor(paperColor(const Color(0xFFFFFFFF))).lightness, lessThan(0.15));
    const navy = Color(0xFF1B3A6B);
    final m = paperColor(navy);
    expect(HSLColor.fromColor(m).hue, closeTo(HSLColor.fromColor(navy).hue, 1.0));
    expect(HSLColor.fromColor(m).lightness, greaterThan(HSLColor.fromColor(navy).lightness));
    expect(paperColor(const Color(0x80000000)).a, closeTo(0.5, 0.01), reason: 'la transparence est conservée');
    expect(paperBackground(dark: false), const Color(0xFFFFFFFF));
    expect(paperBackground(dark: true), isNot(const Color(0xFFFFFFFF)));
  });

  test('le texte affiché en papier sombre est lisible sur le fond sombre', () {
    final ts = toTextStyle(const CharStyle(), map: paperColor);
    expect(contrastRatio(ts.color!, paperBackground(dark: true)), greaterThan(10));
  });

  test('sans transformation, les couleurs du document sont exactes (exports)', () {
    final s = const CharStyle().copyWith(color: 0xFF1B3A6B, highlight: 0xFFFFF176);
    final ts = toTextStyle(s);
    expect(ts.color, const Color(0xFF1B3A6B));
    expect(ts.backgroundColor, const Color(0xFFFFF176));
    expect(toTextStyle(s, map: paperColor).color, isNot(const Color(0xFF1B3A6B)));
  });

  test('réglages par défaut : apparence sombre, papier automatique', () {
    const s = AppSettings();
    expect(s.appearance, Appearance.sombre);
    expect(s.paper, PaperMode.auto);
    expect(paletteById(s.themeId).dark, isTrue);
    expect(paletteById(s.lightThemeId).dark, isFalse);
    expect(parseAppearance('inconnu'), Appearance.sombre);
    expect(parsePaperMode(null), PaperMode.auto);
  });

  group('réglages enregistrés', () {
    sqfliteFfiInit();
    late AppDatabase db;
    setUp(() async => db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath));
    tearDown(() => db.close());

    test('première ouverture : sombre', () async {
      final s = await AppSettings.load(db);
      expect(s.appearance, Appearance.sombre);
      expect(paletteById(s.themeId).dark, isTrue);
    });

    test('ancien thème clair : il reste le thème clair et l’apparence reste claire', () async {
      await db.setSetting('theme', 'papier');
      final s = await AppSettings.load(db);
      expect(s.lightThemeId, 'papier');
      expect(s.appearance, Appearance.clair);
      expect(paletteById(s.themeId).dark, isTrue);
    });

    test('ancien thème sombre : apparence sombre, thème conservé', () async {
      await db.setSetting('theme', 'minuit');
      final s = await AppSettings.load(db);
      expect(s.themeId, 'minuit');
      expect(s.appearance, Appearance.sombre);
    });

    test('choix enregistrés : système et papier blanc', () async {
      await db.setSetting('appearance', 'systeme');
      await db.setSetting('paper', 'blanc');
      await db.setSetting('lightTheme', 'menthe');
      final s = await AppSettings.load(db);
      expect(s.appearance, Appearance.systeme);
      expect(s.paper, PaperMode.blanc);
      expect(s.lightThemeId, 'menthe');
    });
  });
}
