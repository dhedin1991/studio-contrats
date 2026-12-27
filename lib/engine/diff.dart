import 'model.dart';

/// Une ligne de la comparaison : identique, ajoutée ou supprimée.
enum DiffKind { same, added, removed }

class DiffLine {
  const DiffLine(this.kind, this.text);
  final DiffKind kind;
  final String text;
}

/// Texte de chaque bloc : paragraphe = une ligne, tableau = une ligne par rangée.
List<String> documentLines(DocModel m) {
  final out = <String>[];
  for (final b in m.blocks) {
    if (b is Paragraph) {
      final t = b.text.trim();
      if (t.isNotEmpty) out.add(t);
    } else if (b is TableBlock) {
      for (final row in b.cells) {
        final t = row.map((c) => c.map((r) => r.text).join().trim()).join(' | ');
        if (t.replaceAll('|', '').trim().isNotEmpty) out.add(t);
      }
    }
  }
  return out;
}

/// Compare deux listes de lignes (plus longue sous-suite commune).
List<DiffLine> diffLines(List<String> before, List<String> after) {
  final n = before.length, m = after.length;
  final lcs = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      lcs[i][j] = before[i] == after[j] ? lcs[i + 1][j + 1] + 1 : (lcs[i + 1][j] >= lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
    }
  }
  final out = <DiffLine>[];
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (before[i] == after[j]) {
      out.add(DiffLine(DiffKind.same, before[i]));
      i++;
      j++;
    } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
      out.add(DiffLine(DiffKind.removed, before[i++]));
    } else {
      out.add(DiffLine(DiffKind.added, after[j++]));
    }
  }
  while (i < n) {
    out.add(DiffLine(DiffKind.removed, before[i++]));
  }
  while (j < m) {
    out.add(DiffLine(DiffKind.added, after[j++]));
  }
  return out;
}

/// Compare deux documents (contenu JSON). Lève une erreur si un contenu est illisible.
List<DiffLine> compareDocuments(String oldContent, String newContent) =>
    diffLines(documentLines(DocModel.fromJsonString(oldContent)), documentLines(DocModel.fromJsonString(newContent)));
