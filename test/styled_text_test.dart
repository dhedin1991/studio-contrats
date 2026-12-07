import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/editor/styled_text_controller.dart';
import 'package:studio_contrats/engine/model.dart';

TextEditingValue v(String t, [int? cursor]) => TextEditingValue(
    text: t, selection: TextSelection.collapsed(offset: cursor ?? t.length));

void main() {
  const normal = CharStyle();
  const bold = CharStyle(bold: true);

  test('le texte tapé hérite du style précédent', () {
    final c = StyledTextController(runs: [const TextRun('Bonjour', bold)]);
    c.value = v('Bonjour', 7);
    c.value = v('Bonjour !', 9);
    final runs = c.toRuns();
    expect(runs.length, 1);
    expect(runs.first.text, 'Bonjour !');
    expect(runs.first.style.bold, isTrue);
  });

  test('mettre une sélection en gras ne touche que cette sélection', () {
    final c = StyledTextController(runs: [const TextRun('abcdef', normal)]);
    c.selection = const TextSelection(baseOffset: 2, extentOffset: 4);
    c.applyStyle((s) => s.copyWith(bold: true));
    final runs = c.toRuns();
    expect(runs.map((r) => r.text), ['ab', 'cd', 'ef']);
    expect(runs.map((r) => r.style.bold), [false, true, false]);
  });

  test('suppression au milieu : les styles restent alignés', () {
    final c = StyledTextController(runs: [
      const TextRun('ab', normal),
      const TextRun('cd', bold),
      const TextRun('ef', normal),
    ]);
    c.value = v('abef', 2);
    final runs = c.toRuns();
    expect(runs.map((r) => r.text).join(), 'abef');
    expect(runs.length, 1);
    expect(runs.first.style.bold, isFalse);
  });

  test('insertion dans un passage en gras reste en gras', () {
    final c = StyledTextController(runs: [const TextRun('abcd', bold)]);
    c.value = v('abcd', 2);
    c.value = v('abXcd', 3);
    final runs = c.toRuns();
    expect(runs.length, 1);
    expect(runs.first.text, 'abXcd');
    expect(runs.first.style.bold, isTrue);
  });

  test('gras activé sans sélection : s\'applique aux caractères suivants', () {
    final c = StyledTextController(runs: [const TextRun('ab', normal)]);
    c.value = v('ab', 2);
    c.applyStyle((s) => s.copyWith(bold: true));
    c.value = v('abc', 3);
    final runs = c.toRuns();
    expect(runs.map((r) => r.text), ['ab', 'c']);
    expect(runs.map((r) => r.style.bold), [false, true]);
  });

  test('remplacement d\'une partie du texte', () {
    final c = StyledTextController(runs: [
      const TextRun('Hello ', normal),
      const TextRun('world', bold),
    ]);
    c.value = v('Hello there', 11);
    expect(c.toRuns().map((r) => r.text).join(), 'Hello there');
    c.value = v('', 0);
    expect(c.toRuns().single.text, '');
  });

  test('découpe sur retour à la ligne en conservant les styles', () {
    final c = StyledTextController(runs: [
      const TextRun('ab', normal),
      const TextRun('\ncd', bold),
    ]);
    final parts = c.splitLines();
    expect(parts.length, 2);
    expect(parts[0].map((r) => r.text).join(), 'ab');
    expect(parts[1].map((r) => r.text).join(), 'cd');
    expect(parts[1].first.style.bold, isTrue);
  });

  test('currentStyle reflète la sélection', () {
    final c = StyledTextController(runs: [
      const TextRun('ab', normal),
      const TextRun('cd', bold),
    ]);
    c.selection = const TextSelection(baseOffset: 2, extentOffset: 4);
    expect(c.currentStyle.bold, isTrue);
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 2);
    expect(c.currentStyle.bold, isFalse);
  });
}
