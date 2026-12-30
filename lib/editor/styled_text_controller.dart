import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/layout.dart';
import '../engine/model.dart';

/// Contrôleur de texte riche : un style par caractère, conservé pendant la frappe.
class StyledTextController extends TextEditingController {
  StyledTextController({
    required List<TextRun> runs,
    this.lineHeight = 1.15,
  })  : _styles = [
          for (final r in runs)
            for (var i = 0; i < r.text.length; i++) r.style
        ],
        _typing = runs.isEmpty ? const CharStyle() : runs.last.style,
        _prev = runs.map((r) => r.text).join(),
        super(text: runs.map((r) => r.text).join());

  final List<CharStyle> _styles;
  CharStyle _typing;
  String _prev;
  double lineHeight;

  /// Transformation de couleur pour l'affichage seul (papier sombre).
  Color Function(Color)? colorMap;

  /// Appelé après chaque modification du texte ou du style.
  VoidCallback? onEdited;

  /// Appelé quand le texte contient un retour à la ligne (nouveau paragraphe).
  void Function(StyledTextController c)? onNewline;

  /// Style appliqué aux prochains caractères tapés.
  CharStyle get typing => _typing;

  /// Style affiché par la barre d'outils (sélection ou curseur).
  CharStyle get currentStyle {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed || _styles.isEmpty) return _typing;
    return _styles[sel.start.clamp(0, _styles.length - 1)];
  }

  CharStyle _styleAt(int pos) {
    if (_styles.isEmpty) return _typing;
    if (pos > 0) return _styles[math.min(pos, _styles.length) - 1];
    return _styles.first;
  }

  void _sync(String oldText, String newText) {
    final minLen = math.min(oldText.length, newText.length);
    var p = 0;
    while (p < minLen && oldText.codeUnitAt(p) == newText.codeUnitAt(p)) {
      p++;
    }
    var s = 0;
    final maxS = minLen - p;
    while (s < maxS &&
        oldText.codeUnitAt(oldText.length - 1 - s) ==
            newText.codeUnitAt(newText.length - 1 - s)) {
      s++;
    }
    final removed = oldText.length - p - s;
    final inserted = newText.length - p - s;
    if (removed > 0) _styles.removeRange(p, p + removed);
    if (inserted > 0) {
      _styles.insertAll(p, List.filled(inserted, _typing));
    }
    // Garde-fou : une ligne de styles par caractère.
    while (_styles.length < newText.length) {
      _styles.add(_typing);
    }
    if (_styles.length > newText.length) {
      _styles.removeRange(newText.length, _styles.length);
    }
  }

  @override
  set value(TextEditingValue newValue) {
    final oldText = _prev;
    final textChanged = newValue.text != oldText;
    if (textChanged) _sync(oldText, newValue.text);
    super.value = newValue;
    _prev = newValue.text;
    if (textChanged) {
      if (newValue.text.length < oldText.length && newValue.selection.isValid) {
        _typing = _styleAt(newValue.selection.start);
      }
      onEdited?.call();
      if (newValue.text.contains('\n')) onNewline?.call(this);
    } else if (newValue.selection.isValid) {
      _typing = _styleAt(newValue.selection.start);
    }
  }

  /// Applique une transformation de style à la sélection (ou au style de frappe).
  void applyStyle(CharStyle Function(CharStyle) fn) {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed) {
      _typing = fn(_typing);
    } else {
      final a = sel.start.clamp(0, _styles.length);
      final b = sel.end.clamp(0, _styles.length);
      for (var i = a; i < b; i++) {
        _styles[i] = fn(_styles[i]);
      }
      _typing = fn(_typing);
    }
    notifyListeners();
    onEdited?.call();
  }

  /// Transforme le texte sélectionné sans toucher à la mise en forme. [fn] doit garder la même longueur.
  /// Retourne faux s'il n'y a pas de sélection.
  bool transformSelection(String Function(String) fn) {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed) return false;
    final a = sel.start.clamp(0, text.length), b = sel.end.clamp(0, text.length);
    final replaced = fn(text.substring(a, b));
    if (replaced.length != b - a) return false;
    final t = text.replaceRange(a, b, replaced);
    _prev = t;
    super.value = TextEditingValue(text: t, selection: sel);
    onEdited?.call();
    return true;
  }

  /// Remplace tout le contenu (fusion de paragraphes, etc.).
  void setRuns(List<TextRun> runs) {
    _styles
      ..clear()
      ..addAll([
        for (final r in runs)
          for (var i = 0; i < r.text.length; i++) r.style
      ]);
    final t = runs.map((r) => r.text).join();
    _prev = t;
    if (runs.isNotEmpty) _typing = runs.last.style;
    super.value = TextEditingValue(text: t);
  }

  static List<TextRun> _group(String text, List<CharStyle> styles, CharStyle fallback) {
    if (text.isEmpty) return [TextRun('', fallback)];
    final out = <TextRun>[];
    var i = 0;
    while (i < text.length) {
      final st = styles[i];
      var j = i + 1;
      while (j < text.length && styles[j] == st) {
        j++;
      }
      out.add(TextRun(text.substring(i, j), st));
      i = j;
    }
    return out;
  }

  List<TextRun> toRuns() => _group(text, _styles, _typing);

  /// Découpe le contenu à chaque retour à la ligne, en conservant les styles.
  List<List<TextRun>> splitLines() {
    final out = <List<TextRun>>[];
    var start = 0;
    final t = text;
    for (var i = 0; i <= t.length; i++) {
      if (i == t.length || t[i] == '\n') {
        out.add(_group(t.substring(start, i), _styles.sublist(start, i), _typing));
        start = i + 1;
      }
    }
    return out;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final t = text;
    if (t.isEmpty) {
      return TextSpan(style: style, text: '');
    }
    final children = <InlineSpan>[];
    var i = 0;
    while (i < t.length) {
      final st = i < _styles.length ? _styles[i] : _typing;
      var j = i + 1;
      while (j < t.length && (j < _styles.length ? _styles[j] : _typing) == st) {
        j++;
      }
      children.add(TextSpan(
          text: t.substring(i, j), style: toTextStyle(st, lineHeight: lineHeight, map: colorMap)));
      i = j;
    }
    return TextSpan(style: style, children: children);
  }
}
