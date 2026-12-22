import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/features/documents/document_repository.dart';
import 'package:studio_contrats/features/register/register_page.dart';

DocumentRecord _rec(String title) => DocumentRecord(
    id: 'd1', title: title, category: 'contrat', favorite: false, status: 'brouillon', createdAt: DateTime(2027, 1, 2), updatedAt: DateTime(2027, 1, 3));

void main() {
  test('le registre lit le numéro, les parties et le montant', () {
    final m = DocModel()
      ..fields.addAll({'numero_contrat': 'CT-2027-001', 'partie_1': 'Atelier Lumière', 'partie_2': 'Paul Durand', 'montant': '5 000 €', 'date': '02/01/2027'});
    final e = registerEntryFor(_rec('Prêt'), m.toJsonString())!;
    expect(e.number, 'CT-2027-001');
    expect(e.parties, 'Atelier Lumière / Paul Durand');
    expect(e.amount, '5 000 €');
  });

  test('un document sans numéro n’entre pas dans le registre', () {
    expect(registerEntryFor(_rec('Note'), DocModel().toJsonString()), isNull);
    expect(registerEntryFor(_rec('Cassé'), 'pas du json'), isNull);
    expect(registerEntryFor(_rec('Vide'), jsonEncode({})), isNull);
  });

  test('export Excel : séparateur point-virgule et guillemets protégés', () {
    final m = DocModel()..fields.addAll({'numero_contrat': 'CT-2027-002', 'partie_1': 'Dupont "Père" & Fils', 'montant': '1 200 €'});
    final csv = registerCsv([registerEntryFor(_rec('Vente; urgente'), m.toJsonString())!]);
    final lines = csv.trim().split('\n');
    expect(lines.first, startsWith('Numéro;Document;Type'));
    expect(lines[1], contains('"Vente; urgente"'));
    expect(lines[1], contains('"Dupont ""Père"" & Fils"'));
    expect(lines[1], contains('"03/01/2027"'));
  });
}
