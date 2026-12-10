import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/core/providers.dart';
import 'package:studio_contrats/editor/editor_page.dart';
import 'package:studio_contrats/editor/page_preview.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';

class FakeRepo implements DocumentRepository {
  FakeRepo(this.content);

  String content;
  String? saved;

  @override
  Future<DocumentRecord?> get(String id) async => null;

  @override
  Future<String?> loadContent(String id) async => content;

  @override
  Future<void> saveContent(String id, String c, {bool snapshot = false}) async {
    saved = c;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('saisie : aperçu A4 mis à jour et enregistrement automatique', (tester) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeRepo(DocModel().toJsonString());
    await tester.pumpWidget(ProviderScope(
      overrides: [documentRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: EditorPage(docId: 'x'))),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.byType(PagePreview), findsOneWidget);
    expect(find.textContaining('1 page'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Contrat de prêt');
    await tester.pump(const Duration(seconds: 2));

    expect(repo.saved, isNotNull);
    expect(DocModel.fromJsonString(repo.saved).plainText, 'Contrat de prêt');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('un long texte donne plusieurs pages dans le compteur', (tester) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final blocks = [
      for (var i = 0; i < 150; i++) Paragraph(runs: [TextRun('Article $i du contrat', const CharStyle())])
    ];
    final repo = FakeRepo(DocModel(blocks: blocks).toJsonString());
    await tester.pumpWidget(ProviderScope(
      overrides: [documentRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: EditorPage(docId: 'x'))),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('pages'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
