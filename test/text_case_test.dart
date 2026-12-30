import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/editor/styled_text_controller.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/text_case.dart';

void main() {
  test('modifier la casse', () {
    expect(changeCase('Contrat de Prêt é', CaseMode.upper), 'CONTRAT DE PRÊT É');
    expect(changeCase('ÉTÉ Du PRÊT', CaseMode.lower), 'été du prêt');
    expect(changeCase('contrat de prêt à usage-unique', CaseMode.title), 'Contrat De Prêt À Usage-Unique');
    expect(changeCase('le prêt est conclu. il dure un an! ok? oui', CaseMode.sentence), 'Le prêt est conclu. Il dure un an! Ok? Oui');
    expect(changeCase('Straße', CaseMode.upper).length, 'Straße'.length, reason: 'longueur conservée');
  });

  test('la casse change le texte sélectionné sans toucher à la mise en forme', () {
    final bold = const CharStyle().copyWith(bold: true);
    final c = StyledTextController(runs: [const TextRun('Bonjour ', CharStyle()), TextRun('monde', bold)]);
    c.selection = const TextSelection(baseOffset: 3, extentOffset: 13);
    expect(c.transformSelection((t) => changeCase(t, CaseMode.upper)), isTrue);
    expect(c.text, 'BonJOUR MONDE');
    final runs = c.toRuns();
    expect(runs.map((r) => r.text).join(), 'BonJOUR MONDE');
    expect(runs.firstWhere((r) => r.text.contains('MONDE')).style.bold, isTrue);
    expect(runs.firstWhere((r) => r.text.contains('Bon')).style.bold, isFalse);
  });

  test('sans sélection, rien ne change', () {
    final c = StyledTextController(runs: [const TextRun('abc', CharStyle())]);
    c.selection = const TextSelection.collapsed(offset: 1);
    expect(c.transformSelection((t) => t.toUpperCase()), isFalse);
    expect(c.text, 'abc');
  });
}
