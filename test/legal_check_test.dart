import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/billing.dart';
import 'package:studio_contrats/engine/legal_check.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/templates.dart';

DocModel _m(Map<String, String> f, [List<String> lines = const []]) =>
    DocModel(fields: f, blocks: [for (final l in lines) Paragraph(runs: [TextRun(l, const CharStyle())])]);

Set<String> _titles(DocModel m, {bool sig = true}) => checkConsistency(m, hasSignature: sig).map((i) => i.title).toSet();

void main() {
  test('montant en chiffres et en lettres cohérents : aucun avertissement', () {
    final m = _m({'montant': '1 500 €', 'montant_en_lettres': montantEnLettres('1 500 €')!});
    expect(_titles(m), isNot(contains('Montant différent en chiffres et en lettres')));
  });

  test('montant en chiffres différent des lettres : avertissement', () {
    final m = _m({'montant': '1 500 €', 'montant_en_lettres': 'deux mille euros'});
    expect(_titles(m), contains('Montant différent en chiffres et en lettres'));
  });

  test('date de fin avant le début, et date inexistante', () {
    expect(_titles(_m({'date_debut': '01/06/2027', 'date_fin': '01/05/2027'})), contains('Dates incohérentes'));
    expect(_titles(_m({'date_debut': '01/06/2027', 'date_fin': '01/07/2027'})), isNot(contains('Dates incohérentes')));
    expect(_titles(_m({'date_echeance': '31/02/2027'})), contains('Date invalide'));
  });

  test('parties identiques, taux inhabituel ou illisible', () {
    expect(_titles(_m({'partie_1': 'Paul Durand', 'partie_2': ' paul  durand '})), contains('Parties identiques'));
    expect(_titles(_m({'taux_interet': '85'})), contains('Taux inhabituel'));
    expect(_titles(_m({'taux_interet': 'beaucoup'})), contains('Taux illisible'));
    expect(_titles(_m({'taux_interet': '6,5'})), isNot(contains('Taux inhabituel')));
  });

  test('passages à compléter et signature absente', () {
    final m = _m({'partie_1': 'A'}, ['Fait à ………, le ………', 'Texte normal']);
    final t = checkConsistency(m, hasSignature: false).map((i) => i.title).toSet();
    expect(t, containsAll(['Passages à compléter', 'Aucune signature insérée']));
    expect(_titles(_m({'partie_1': 'A'}, ['Texte normal'])), isNot(contains('Passages à compléter')));
  });

  test('la note « à supprimer » des modèles de contrat déclenche un avertissement jusqu’à sa suppression', () {
    final contrat = kTemplates.firstWhere((t) => t.kind == TemplateKind.contract);
    final m = buildTemplate(contrat);
    expect(_titles(m), contains('Note « à supprimer » encore présente'));
    m.blocks.removeWhere((b) => b is Paragraph && b.text.startsWith(kDraftNoteMarker));
    expect(_titles(m), isNot(contains('Note « à supprimer » encore présente')));
    // Les courriers et documents n'ont pas cette note.
    final courrier = kTemplates.firstWhere((t) => t.kind == TemplateKind.letter);
    expect(_titles(buildTemplate(courrier)), isNot(contains('Note « à supprimer » encore présente')));
  });

  test('un document propre n’a aucune remarque', () {
    final m = _m({'partie_1': 'A', 'partie_2': 'B', 'montant': '1000 €', 'montant_en_lettres': montantEnLettres('1000 €')!, 'date_debut': '01/01/2027', 'date_fin': '01/01/2028'}, ['Texte.']);
    expect(checkConsistency(m, hasSignature: true), isEmpty);
  });
}
