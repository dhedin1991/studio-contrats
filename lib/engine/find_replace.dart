import 'dart:convert';

import 'model.dart';

/// Recherche et remplacement dans le texte du document (paragraphes et cellules de tableau).
/// Le style de chaque caractère est conservé ; le texte remplacé prend le style du premier
/// caractère trouvé.

String _key(CharStyle s) => jsonEncode(s.toJson());

String _norm(String s, bool matchCase) => matchCase ? s : s.toLowerCase();

List<List<TextRun>> _allRunLists(DocModel m) {
  final out = <List<TextRun>>[];
  for (final b in m.blocks) {
    if (b is Paragraph) {
      out.add(b.runs);
    } else if (b is TableBlock) {
      for (final row in b.cells) {
        for (final c in row) {
          out.add(c);
        }
      }
    }
  }
  return out;
}

String _plain(List<TextRun> runs) => runs.map((r) => r.text).join();

/// Nombre d'occurrences de [query] dans le document.
int countMatches(DocModel m, String query, {bool matchCase = false}) {
  if (query.isEmpty) return 0;
  final q = _norm(query, matchCase);
  var n = 0;
  for (final runs in _allRunLists(m)) {
    final t = _norm(_plain(runs), matchCase);
    var i = 0;
    while ((i = t.indexOf(q, i)) >= 0) {
      n++;
      i += q.length;
    }
  }
  return n;
}

List<TextRun> _replaceIn(List<TextRun> runs, String query, String repl, bool matchCase, int limit, List<int> done) {
  final text = _plain(runs);
  final t = _norm(text, matchCase);
  final q = _norm(query, matchCase);
  if (!t.contains(q)) return runs;
  // style par caractère
  final styles = <CharStyle>[];
  for (final r in runs) {
    for (var i = 0; i < r.text.length; i++) {
      styles.add(r.style);
    }
  }
  final chars = <String>[];
  final outStyles = <CharStyle>[];
  var i = 0;
  while (i < text.length) {
    if ((limit < 0 || done[0] < limit) && t.startsWith(q, i)) {
      final st = styles[i];
      for (final ch in repl.split('')) {
        chars.add(ch);
        outStyles.add(st);
      }
      done[0]++;
      i += q.length;
    } else {
      chars.add(text[i]);
      outStyles.add(styles[i]);
      i++;
    }
  }
  // reconstruire les segments de même style
  final res = <TextRun>[];
  var buf = StringBuffer();
  CharStyle? cur;
  for (var k = 0; k < chars.length; k++) {
    final st = outStyles[k];
    if (cur != null && _key(cur) != _key(st)) {
      res.add(TextRun(buf.toString(), cur));
      buf = StringBuffer();
    }
    cur = st;
    buf.write(chars[k]);
  }
  if (cur != null) res.add(TextRun(buf.toString(), cur));
  if (res.isEmpty) return runs.isEmpty ? runs : [TextRun('', runs.first.style)];
  return res;
}

/// Remplace jusqu'à [limit] occurrences (toutes si [limit] < 0) et retourne leur nombre.
int replaceMatches(DocModel m, String query, String replacement, {bool matchCase = false, int limit = -1}) {
  if (query.isEmpty) return 0;
  final done = [0];
  for (final b in m.blocks) {
    if (limit >= 0 && done[0] >= limit) break;
    if (b is Paragraph) {
      b.runs = _replaceIn(b.runs, query, replacement, matchCase, limit, done);
    } else if (b is TableBlock) {
      for (var r = 0; r < b.cells.length; r++) {
        for (var c = 0; c < b.cells[r].length; c++) {
          if (limit >= 0 && done[0] >= limit) break;
          b.cells[r][c] = _replaceIn(b.cells[r][c], query, replacement, matchCase, limit, done);
        }
      }
    }
  }
  return done[0];
}

/// Nombre de mots du document.
int wordCount(DocModel m) {
  var n = 0;
  for (final runs in _allRunLists(m)) {
    final t = _plain(runs).trim();
    if (t.isNotEmpty) n += t.split(RegExp(r'\s+')).length;
  }
  return n;
}
