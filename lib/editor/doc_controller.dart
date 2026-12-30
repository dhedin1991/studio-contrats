import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ids.dart';
import '../engine/elements.dart';
import '../engine/design.dart';
import '../engine/model.dart';
import '../engine/billing.dart' show Currency, montantEnLettres;
import '../engine/find_replace.dart';
import '../engine/schedule.dart';
import '../engine/text_case.dart';
import '../engine/toc.dart';
import 'decor.dart';
import 'paper_theme.dart';
import 'styled_text_controller.dart';

/// Chef d'orchestre de l'édition : modèle du document, contrôleurs de texte,
/// focus, et opérations de structure (paragraphes, tableaux, sauts de page).
class DocController extends ChangeNotifier {
  DocController(this.model, {this.onChanged})
      : _baseline = model.toJsonString(),
        _autoWords = montantEnLettres(model.fields['montant'] ?? '') ?? '';

  final DocModel model;

  /// Appelé après toute modification (pour l'enregistrement automatique et la mise en page).
  final VoidCallback? onChanged;

  // ---------------------------------------------------------------- annuler / rétablir

  static const _maxUndo = 100;
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _baseline; // état à la fin de la dernière série de modifications
  Timer? _burst; // regroupe la frappe continue en une seule étape
  bool _restoring = false;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Enregistre l'état précédent AVANT la première modification d'une série.
  void _changed() {
    if (!_restoring) {
      if (_burst == null) {
        _undo.add(_baseline);
        if (_undo.length > _maxUndo) _undo.removeAt(0);
        _redo.clear();
      }
      _burst?.cancel();
      _burst = Timer(const Duration(milliseconds: 700), _closeBurst);
    }
    onChanged?.call();
  }

  void _closeBurst() {
    _burst?.cancel();
    _burst = null;
    _baseline = snapshot().toJsonString();
  }

  void undo() => _travel(_undo, _redo);
  void redo() => _travel(_redo, _undo);

  void _travel(List<String> from, List<String> to) {
    if (_burst != null) _closeBurst();
    if (from.isEmpty) return;
    final current = snapshot().toJsonString();
    final target = from.removeLast();
    to.add(current);
    _restoreFrom(target);
  }

  void _restoreFrom(String json) {
    final m = DocModel.fromJsonString(json);
    _restoring = true;
    model
      ..setup = m.setup
      ..blocks = m.blocks
      ..elements = m.elements
      ..header = m.header
      ..footer = m.footer
      ..fields = m.fields
      ..designId = m.designId
      ..designPalette = m.designPalette;
    _baseline = json;
    selectedId = null;
    activeKey = null;
    _resetControllers();
    notifyListeners();
    onChanged?.call();
    _restoring = false;
  }

  final Map<String, StyledTextController> _ctl = {};
  final Map<String, FocusNode> _focus = {};
  final List<StyledTextController> _graveyard = [];
  String? activeKey;
  bool _disposed = false;

  // ---------------------------------------------------------------- contrôleurs

  static String cellKey(String blockId, int r, int c) => '$blockId:$r:$c';

  Color Function(Color)? _paperMap;

  /// Papier sombre : ne change que l'affichage de la rédaction, jamais le document.
  void setPaperDark(bool dark) {
    _paperMap = dark ? paperColor : null;
    for (final c in _ctl.values) {
      c.colorMap = _paperMap;
    }
  }

  StyledTextController controllerFor(String key, List<TextRun> runs,
      {double lineHeight = 1.15}) {
    var c = _ctl[key];
    if (c == null) {
      c = StyledTextController(runs: runs, lineHeight: lineHeight)
        ..onEdited = _edited
        ..onNewline = _newline
        ..colorMap = _paperMap;
      _ctl[key] = c;
    }
    c.lineHeight = lineHeight;
    return c;
  }

  FocusNode focusNodeFor(String key) {
    var f = _focus[key];
    if (f == null) {
      f = FocusNode();
      f.addListener(() {
        if (_focus[key]?.hasFocus == true && activeKey != key) {
          activeKey = key;
          notifyListeners();
        }
      });
      _focus[key] = f;
    }
    return f;
  }

  StyledTextController? get activeController =>
      activeKey == null ? null : _ctl[activeKey];

  String? _keyOf(StyledTextController c) {
    for (final e in _ctl.entries) {
      if (identical(e.value, c)) return e.key;
    }
    return null;
  }

  void _edited() {
    notifyListeners();
    _changed();
  }

  /// Recopie le texte des contrôleurs dans le modèle.
  DocModel snapshot() {
    for (final b in model.blocks) {
      if (b is Paragraph) {
        final c = _ctl[b.id];
        if (c != null) b.runs = c.toRuns();
      } else if (b is TableBlock) {
        for (var r = 0; r < b.rowCount; r++) {
          for (var col = 0; col < b.colCount; col++) {
            final c = _ctl[cellKey(b.id, r, col)];
            if (c != null) b.cells[r][col] = c.toRuns();
          }
        }
      }
    }
    return model;
  }

  void _resetControllers() {
    _graveyard.addAll(_ctl.values);
    _ctl.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in _graveyard) {
        c.dispose();
      }
      _graveyard.clear();
    });
  }

  void _structureChanged({String? focusKey, int offset = 0}) {
    _resetControllers();
    notifyListeners();
    _changed();
    if (focusKey != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_disposed) return;
        focusNodeFor(focusKey).requestFocus();
        final c = _ctl[focusKey];
        if (c != null) {
          c.selection = TextSelection.collapsed(offset: offset.clamp(0, c.text.length));
        }
      });
    }
  }

  /// Les valeurs des champs automatiques ont changé (aperçu et enregistrement).
  String _autoWords;

  /// Tient à jour « montant en lettres » tant qu'il n'a pas été modifié à la main.
  void _syncAutoWords() {
    if (!model.fields.containsKey('montant') && !model.fieldKeys.contains('montant_en_lettres')) return;
    final auto = montantEnLettres(model.fields['montant'] ?? '') ?? '';
    final cur = model.fields['montant_en_lettres'] ?? '';
    if (cur.isEmpty || cur == _autoWords) {
      _autoWords = auto;
      if (auto.isEmpty) {
        model.fields.remove('montant_en_lettres');
      } else {
        model.fields['montant_en_lettres'] = auto;
      }
    }
  }

  void fieldsChanged() {
    _syncAutoWords();
    notifyListeners();
    _changed();
  }

  /// À appeler après une modification directe du modèle (assistant, champs…).
  void modelEdited() {
    _structureChanged();
  }

  /// Insère du texte à la position du curseur dans le paragraphe actif. Retourne false s'il n'y en a pas.
  bool insertAtCursor(String text) {
    final c = activeController;
    if (c == null) return false;
    final v = c.value;
    final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final neu = v.text.replaceRange(sel.start, sel.end, text);
    c.value = TextEditingValue(
        text: neu, selection: TextSelection.collapsed(offset: sel.start + text.length));
    return true;
  }

  void refocus() {
    final k = activeKey;
    if (k != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) focusNodeFor(k).requestFocus();
      });
    }
  }

  // ---------------------------------------------------------------- accès

  int indexOfBlock(String id) => model.blocks.indexWhere((b) => b.id == id);

  /// Bloc contenant le champ actif (paragraphe ou tableau).
  Block? get activeBlock {
    final k = activeKey;
    if (k == null) return null;
    final id = k.split(':').first;
    final i = indexOfBlock(id);
    return i < 0 ? null : model.blocks[i];
  }

  Paragraph? get activeParagraph {
    final b = activeBlock;
    return b is Paragraph ? b : null;
  }

  CharStyle get currentStyle => activeController?.currentStyle ?? const CharStyle();

  // ---------------------------------------------------------------- texte

  /// Modifier la casse du texte sélectionné.
  bool changeSelectionCase(CaseMode mode) {
    final c = activeController;
    if (c == null) return false;
    snapshot();
    final ok = c.transformSelection((t) => changeCase(t, mode));
    refocus();
    return ok;
  }

  CharStyle? _formatPainter;

  /// Reproduire la mise en forme : un premier appui copie le style de la sélection, un second l'applique.
  bool get formatPainterArmed => _formatPainter != null;

  void useFormatPainter() {
    final c = activeController;
    if (c == null) return;
    final held = _formatPainter;
    if (held == null) {
      _formatPainter = c.currentStyle;
      notifyListeners();
    } else {
      _formatPainter = null;
      snapshot();
      c.applyStyle((_) => held);
      refocus();
      notifyListeners();
    }
  }

  void applyCharStyle(CharStyle Function(CharStyle) fn) {
    activeController?.applyStyle(fn);
    refocus();
  }

  // ---------------------------------------------------------------- paragraphe

  void _mutateParagraph(void Function(Paragraph p) fn, {bool reset = false}) {
    final p = activeParagraph;
    if (p == null) return;
    final key = activeKey;
    snapshot();
    fn(p);
    if (reset) {
      _structureChanged(focusKey: key, offset: _ctl[key]?.selection.start ?? 0);
    } else {
      final c = _ctl[p.id];
      c?.lineHeight = p.lineHeight;
      notifyListeners();
      _changed();
      refocus();
    }
  }

  /// Nombre de colonnes du paragraphe actif (1 si aucun).
  int get activeColumns => activeParagraph?.columns ?? 1;

  /// Met en colonnes (1 à 3) : [scope] = 'one' (ce paragraphe), 'run' (la suite de paragraphes
  /// autour du curseur, bornée par un tableau ou un saut de page) ou 'all' (tout le document).
  void setColumns(int n, {String scope = 'run'}) {
    final p = activeParagraph;
    if (p == null) return;
    final i = model.blocks.indexOf(p);
    if (i < 0) return;
    snapshot();
    var a = i, b = i;
    if (scope == 'run') {
      while (a > 0 && model.blocks[a - 1] is Paragraph) {
        a--;
      }
      while (b + 1 < model.blocks.length && model.blocks[b + 1] is Paragraph) {
        b++;
      }
    } else if (scope == 'all') {
      a = 0;
      b = model.blocks.length - 1;
    }
    for (var k = a; k <= b; k++) {
      final bl = model.blocks[k];
      if (bl is Paragraph) bl.columns = n.clamp(1, 3);
    }
    notifyListeners();
    _changed();
    refocus();
  }

  void setAlign(ParaAlign a) => _mutateParagraph((p) => p.align = a);

  void setLineHeight(double v) => _mutateParagraph((p) => p.lineHeight = v);

  void setSpaceAfter(double v) => _mutateParagraph((p) => p.spaceAfter = v);

  void setSpaceBefore(double v) => _mutateParagraph((p) => p.spaceBefore = v);

  void changeIndent(double delta) =>
      _mutateParagraph((p) => p.indent = (p.indent + delta).clamp(0, 200).toDouble());

  void toggleList(ListKind kind) =>
      _mutateParagraph((p) => p.list = p.list == kind ? ListKind.none : kind);

  void setPreset(ParaPreset preset) =>
      _mutateParagraph((p) => p.applyPreset(preset), reset: true);

  // ---------------------------------------------------------------- structure

  Paragraph insertParagraphAfter(String blockId, {List<TextRun>? runs}) {
    snapshot();
    final i = indexOfBlock(blockId);
    final base = i >= 0 && model.blocks[i] is Paragraph
        ? (model.blocks[i] as Paragraph).copyEmpty()
        : Paragraph();
    if (runs != null) base.runs = runs;
    model.blocks.insert(i < 0 ? model.blocks.length : i + 1, base);
    _structureChanged(focusKey: base.id);
    return base;
  }

  /// Remplace du texte dans tout le document ; retourne le nombre de remplacements.
  int replaceText(String query, String replacement, {bool matchCase = false, int limit = -1}) {
    snapshot();
    final n = replaceMatches(model, query, replacement, matchCase: matchCase, limit: limit);
    if (n > 0) _structureChanged();
    return n;
  }

  /// Insère une page de garde au tout début du document.
  void insertCoverPage({required String title, String subtitle = '', String organisation = '', String date = ''}) {
    snapshot();
    model.blocks.insertAll(0, buildCoverPage(title: title, subtitle: subtitle, organisation: organisation, date: date));
    _structureChanged();
  }

  /// Insère un tableau de remboursement sous le curseur (ou à la fin du document).
  void insertRepaymentSchedule(List<ScheduleRow> rows, Currency cur) {
    final blocks = scheduleBlocks(rows, cur);
    if (blocks.isEmpty) return;
    snapshot();
    final at = activeBlock == null ? model.blocks.length : indexOfBlock(activeBlock!.id) + 1;
    model.blocks.insertAll(at.clamp(0, model.blocks.length), blocks);
    _structureChanged();
  }

  bool get hasToc => tocIndex(model) >= 0;

  /// Insère la table des matières sous le curseur, ou la met à jour si elle existe déjà.
  void insertOrUpdateTableOfContents() {
    snapshot();
    final at = activeBlock == null ? 0 : indexOfBlock(activeBlock!.id) + 1;
    insertOrUpdateToc(model, at: at);
    _structureChanged();
  }

  void insertPageBreak() {
    snapshot();
    final i = activeBlock == null ? model.blocks.length - 1 : indexOfBlock(activeBlock!.id);
    final after = Paragraph();
    model.blocks.insertAll(i + 1, [PageBreakBlock(), after]);
    _structureChanged(focusKey: after.id);
  }

  void insertTable(int rows, int cols) {
    snapshot();
    final i = activeBlock == null ? model.blocks.length - 1 : indexOfBlock(activeBlock!.id);
    final table = TableBlock.empty(rows, cols);
    final after = Paragraph();
    model.blocks.insertAll(i + 1, [table, after]);
    _structureChanged(focusKey: cellKey(table.id, 0, 0));
  }

  void deleteBlock(String id) {
    snapshot();
    final i = indexOfBlock(id);
    if (i < 0) return;
    model.blocks.removeAt(i);
    if (model.blocks.isEmpty) model.blocks.add(Paragraph());
    final next = model.blocks[i.clamp(0, model.blocks.length - 1)];
    _structureChanged(focusKey: next is Paragraph ? next.id : null);
  }

  void moveBlock(String id, int delta) {
    snapshot();
    final i = indexOfBlock(id);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= model.blocks.length) return;
    final b = model.blocks.removeAt(i);
    model.blocks.insert(j, b);
    _structureChanged(focusKey: b is Paragraph ? b.id : null);
  }

  /// Fusionne le paragraphe avec le précédent.
  void mergeWithPrevious(String id) {
    snapshot();
    final i = indexOfBlock(id);
    if (i <= 0) return;
    final cur = model.blocks[i];
    final prev = model.blocks[i - 1];
    if (cur is! Paragraph || prev is! Paragraph) return;
    final offset = prev.text.length;
    prev.runs = [...prev.runs.where((r) => r.text.isNotEmpty), ...cur.runs];
    if (prev.runs.isEmpty) prev.runs = [const TextRun('', CharStyle())];
    model.blocks.removeAt(i);
    _structureChanged(focusKey: prev.id, offset: offset);
  }

  void _newline(StyledTextController c) {
    final key = _keyOf(c);
    if (key == null) return;
    if (key.contains(':')) {
      // Cellule de tableau : pas de retour à la ligne, remplacé par un espace.
      Future.microtask(() {
        if (_disposed) return;
        final t = c.text.replaceAll('\n', ' ');
        c.value = TextEditingValue(
            text: t, selection: TextSelection.collapsed(offset: t.length));
      });
      return;
    }
    Future.microtask(() {
      if (_disposed || !identical(_ctl[key], c)) return;
      final parts = c.splitLines();
      final i = indexOfBlock(key);
      if (i < 0 || model.blocks[i] is! Paragraph) return;
      snapshot();
      final p = model.blocks[i] as Paragraph;
      p.runs = parts.first;
      Paragraph? last;
      var at = i + 1;
      for (final runs in parts.skip(1)) {
        final np = p.copyEmpty()..runs = runs;
        model.blocks.insert(at++, np);
        last = np;
      }
      _structureChanged(focusKey: last?.id ?? key);
    });
  }

  // ---------------------------------------------------------------- tableaux

  (int, int)? _activeCell() {
    final k = activeKey;
    if (k == null) return null;
    final parts = k.split(':');
    if (parts.length != 3) return null;
    return (int.parse(parts[1]), int.parse(parts[2]));
  }

  TableBlock? get activeTable {
    final b = activeBlock;
    return b is TableBlock ? b : null;
  }

  void tableOp(String op) {
    final t = activeTable;
    final cell = _activeCell();
    if (t == null) return;
    final r = cell?.$1 ?? 0;
    final c = cell?.$2 ?? 0;
    if (op == 'mergeRight' && c + t.spanAt(r, c) >= t.colCount) return; // rien à fusionner à droite
    if (op == 'unmerge' && !t.spans.containsKey('$r:$c')) return;
    snapshot();
    switch (op) {
      case 'mergeRight':
        t.mergeRight(r, c);
      case 'unmerge':
        t.unmerge(r, c);
      case 'rowBefore':
        t.addRow(r);
      case 'colBefore':
        t.addColumn(c);
      case 'equalWidths':
        t.weights = null;
      case 'rowAfter':
        t.addRow(r + 1);
      case 'colAfter':
        t.addColumn(c + 1);
      case 'delRow':
        t.removeRow(r);
      case 'delCol':
        t.removeColumn(c);
      case 'delTable':
        deleteBlock(t.id);
        return;
      case 'borders':
        t.borders = !t.borders;
      case 'headerRow':
        t.headerRow = !t.headerRow;
      default:
        if (op.startsWith('widths:')) {
          t.setWidthPercents([for (final s in op.substring(7).split(',')) double.tryParse(s) ?? 0]);
        } else if (op.startsWith('fill:')) {
          final v = op.substring(5);
          t.setFill(r, c, v == 'none' ? null : int.parse(v));
        } else if (op.startsWith('fillRow:')) {
          final v = op.substring(8);
          t.setRowFill(r, v == 'none' ? null : int.parse(v));
        }
    }
    _structureChanged(focusKey: cellKey(t.id, r.clamp(0, t.rowCount - 1), c.clamp(0, t.colCount - 1)));
  }

  // ---------------------------------------------------------------- éléments (images, filigranes)

  String? selectedId;

  DocElement? get selected {
    for (final e in model.elements) {
      if (e.id == selectedId) return e;
    }
    return null;
  }

  void select(String? id) {
    if (selectedId == id) return;
    selectedId = id;
    notifyListeners();
  }

  void _elementsChanged() {
    notifyListeners();
    _changed();
  }

  /// Ajoute une image (logo, photo…) à l'emplacement choisi ; [aspect] = largeur / hauteur.
  DocElement addImage(String assetId, double aspect,
      {Slot slot = Slot.center, double width = 200, bool front = false, String name = ''}) {
    final w = width.clamp(20.0, model.setup.pageWidth).toDouble();
    final h = w / (aspect <= 0 ? 1 : aspect);
    final pos = slotPosition(slot, model.setup, w, h);
    final e = DocElement(
        id: newId(),
        kind: ElementKind.image,
        assetId: assetId,
        name: name,
        x: pos.x,
        y: pos.y,
        w: w,
        h: h,
        front: front);
    model.elements.add(e);
    selectedId = e.id;
    _elementsChanged();
    return e;
  }

  /// Arrière-plan plein page, derrière le texte et verrouillé pour ne pas bouger par accident.
  DocElement addBackground(String assetId,
      {double opacity = 1, PageScope scope = PageScope.all, String name = ''}) {
    final s = model.setup;
    final e = DocElement(
        id: newId(),
        kind: ElementKind.image,
        assetId: assetId,
        name: name,
        w: s.pageWidth,
        h: s.pageHeight,
        opacity: opacity,
        scope: scope,
        locked: true,
        fullPage: true);
    // Les arrière-plans passent tout en bas de la pile.
    model.elements.insert(0, e);
    selectedId = e.id;
    _elementsChanged();
    return e;
  }

  DocElement addWatermark(String text,
      {int color = 0xFF808080,
      double fontSize = 72,
      double rotation = -35,
      double opacity = 0.18,
      Slot slot = Slot.center}) {
    final size = measureWatermark(text, fontSize);
    final pos = slotPosition(slot, model.setup, size.width, size.height);
    final e = DocElement(
        id: newId(),
        kind: ElementKind.watermark,
        text: text,
        name: 'Filigrane',
        x: pos.x,
        y: pos.y,
        w: size.width,
        h: size.height,
        rotation: rotation,
        opacity: opacity,
        colorValue: color,
        fontSize: fontSize);
    model.elements.add(e);
    selectedId = e.id;
    _elementsChanged();
    return e;
  }

  static const draftWatermarkName = 'Brouillon';

  bool get hasDraftWatermark => model.elements.any((e) => e.name == draftWatermarkName);

  /// Ajoute ou retire le filigrane « BROUILLON » en un clic (retirer = version finale).
  void toggleDraftWatermark() {
    final existing = model.elements.where((e) => e.name == draftWatermarkName).map((e) => e.id).toList();
    if (existing.isNotEmpty) {
      for (final id in existing) {
        removeElement(id);
      }
      return;
    }
    final e = addWatermark('BROUILLON', color: 0xFFC0392B, opacity: 0.16);
    e.name = draftWatermarkName;
    e.locked = true;
    _elementsChanged();
  }

  void updateElement(String id, void Function(DocElement e) fn) {
    for (final e in model.elements) {
      if (e.id == id) {
        fn(e);
        if (e.kind == ElementKind.watermark) {
          final size = measureWatermark(e.text, e.fontSize);
          final c = e.rect.center;
          e.w = size.width;
          e.h = size.height;
          e.x = c.dx - e.w / 2;
          e.y = c.dy - e.h / 2;
        }
        _elementsChanged();
        return;
      }
    }
  }

  void placeInSlot(String id, Slot slot) {
    updateElement(id, (e) {
      if (slot == Slot.background) {
        e.fullPage = true;
        e.front = false;
        e.rotation = 0;
        e.locked = true;
        return;
      }
      e.fullPage = false;
      if (e.w >= model.setup.pageWidth - 1 && e.h >= model.setup.pageHeight - 1) {
        e.w = model.setup.pageWidth / 2;
        e.h = e.w * model.setup.pageHeight / model.setup.pageWidth;
      }
      final pos = slotPosition(slot, model.setup, e.w, e.h);
      e.x = pos.x;
      e.y = pos.y;
    });
  }

  /// Déplacement à la souris / au doigt (ignoré si l'élément est verrouillé).
  void moveElement(String id, double dx, double dy) {
    final e = model.elements.where((e) => e.id == id).firstOrNull;
    if (e == null || e.locked || e.fullPage) return;
    updateElement(id, (e) {
      e.x += dx;
      e.y += dy;
    });
  }

  /// Redimensionne en gardant les proportions (images) ou en agrandissant le texte (filigranes).
  void resizeElementTo(String id, double newWidth) {
    final e = model.elements.where((e) => e.id == id).firstOrNull;
    if (e == null || e.locked || e.fullPage) return;
    final w = newWidth.clamp(16.0, model.setup.pageWidth * 2).toDouble();
    updateElement(id, (e) {
      if (e.kind == ElementKind.watermark) {
        e.fontSize = (e.fontSize * w / e.w).clamp(8.0, 400.0).toDouble();
      } else {
        final ratio = e.h / e.w;
        e.w = w;
        e.h = w * ratio;
      }
    });
  }

  void removeElement(String id) {
    model.elements.removeWhere((e) => e.id == id);
    if (selectedId == id) selectedId = null;
    _elementsChanged();
  }

  DocElement? duplicateElement(String id) {
    final e = model.elements.where((e) => e.id == id).firstOrNull;
    if (e == null) return null;
    final c = e.copy(newId())
      ..x = e.x + 18
      ..y = e.y + 18
      ..locked = false;
    final i = model.elements.indexOf(e);
    model.elements.insert(i + 1, c);
    selectedId = c.id;
    _elementsChanged();
    return c;
  }

  /// Avancer (+1) ou reculer (−1) d'un cran dans la pile des calques.
  void moveElementZ(String id, int delta) {
    final i = model.elements.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final j = (i + delta).clamp(0, model.elements.length - 1);
    if (i == j) return;
    final e = model.elements.removeAt(i);
    model.elements.insert(j, e);
    _elementsChanged();
  }

  void setHeader(HeaderConfig h) {
    model.header = h;
    _elementsChanged();
  }

  void setFooter(FooterConfig f) {
    model.footer = f;
    _elementsChanged();
  }

  // ---------------------------------------------------------------- page

  /// Applique un design de page (cadres, bandeaux, polices et couleurs des titres, marges).
  /// Le texte n'est jamais modifié.
  void applyPageDesign(String designId, String paletteId) {
    snapshot();
    applyDesign(model, designId, paletteId);
    _resetControllers();
    notifyListeners();
    _changed();
  }

  void updatePageSetup(void Function(PageSetup s) fn) {
    fn(model.setup);
    notifyListeners();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _burst?.cancel();
    for (final c in _ctl.values) {
      c.dispose();
    }
    for (final c in _graveyard) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }
}
