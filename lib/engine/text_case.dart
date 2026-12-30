/// Modifier la casse, comme dans Word. Chaque caractère reste un seul caractère
/// (« ß » ne devient pas « SS »), donc la mise en forme du texte n'est jamais décalée.
enum CaseMode { upper, lower, title, sentence }

String _map1(String ch, bool up) {
  final r = up ? ch.toUpperCase() : ch.toLowerCase();
  return r.length == ch.length ? r : ch;
}

String changeCase(String text, CaseMode mode) {
  switch (mode) {
    case CaseMode.upper:
      return text.split('').map((c) => _map1(c, true)).join();
    case CaseMode.lower:
      return text.split('').map((c) => _map1(c, false)).join();
    case CaseMode.title:
      final b = StringBuffer();
      var start = true;
      for (final c in text.split('')) {
        b.write(_map1(c, start));
        start = c.trim().isEmpty || c == '-' || c == '\u00A0' || c == '/';
      }
      return b.toString();
    case CaseMode.sentence:
      final b = StringBuffer();
      var start = true;
      for (final c in text.split('')) {
        final isLetter = c.toLowerCase() != c.toUpperCase();
        if (isLetter) {
          b.write(_map1(c, start));
          start = false;
        } else {
          b.write(c);
          if (c == '.' || c == '!' || c == '?' || c == '\n') start = true;
        }
      }
      return b.toString();
  }
}
