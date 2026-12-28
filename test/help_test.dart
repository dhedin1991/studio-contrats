import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/features/help/help_content.dart';
import 'package:studio_contrats/features/help/help_page.dart';

void main() {
  test('chaque chapitre est dans un groupe, sans doublon ni titre inconnu', () {
    final titles = kHelpChapters.map((c) => c.title).toList();
    expect(titles.toSet().length, titles.length, reason: 'titres en double');
    for (final t in titles) {
      expect(helpGroupOf(t), isNotNull, reason: 'chapitre sans groupe : $t');
    }
    for (final g in kHelpGroups) {
      for (final t in g.$2) {
        expect(titles, contains(t), reason: 'groupe ${g.$1} : chapitre inconnu $t');
      }
    }
    expect(kHelpChapters.every((c) => c.paragraphs.isNotEmpty), isTrue);
  });

  test('le mode d’emploi couvre les grandes fonctions', () {
    final all = kHelpChapters.map((c) => c.title).join('|');
    for (final k in ['Premiers pas', 'Factures', 'Word, PDF', 'cachets', 'signatures', 'Sauvegarde', 'Questions fréquentes']) {
      expect(all.toLowerCase(), contains(k.toLowerCase()));
    }
  });

  testWidgets('la liste affiche les groupes puis le chapitre choisi', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HelpPage())));
    expect(find.text('DÉMARRER'), findsOneWidget);
    expect(find.text('Premiers pas en 10 minutes'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'virement');
    await tester.pump();
    expect(find.text('DÉMARRER'), findsNothing);
    expect(find.byKey(const ValueKey('help-chapter-0')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('help-chapter-0')), matching: find.text('Factures, bons de livraison et virements')), findsOneWidget);
  });
}
