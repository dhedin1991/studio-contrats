import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../engine/model.dart';
import 'pdf_import.dart';

/// Résultat d'une importation : le document et ce qui n'a pas pu être repris.
class ImportResult {
  ImportResult(this.model, {this.images = 0, this.warnings = const []});

  final DocModel model;
  final int images;
  final List<String> warnings;
}

class ImportException implements Exception {
  ImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

String _font(String? name) {
  final n = (name ?? '').toLowerCase();
  if (n.contains('times') || n.contains('garamond') || n.contains('serif') && !n.contains('sans')) return 'LiberationSerif';
  if (n.contains('arial') || n.contains('helvetica') || n.contains('verdana') || n.contains('tahoma')) return 'LiberationSans';
  if (n.contains('cambria') || n.contains('georgia') || n.contains('palatino') || n.contains('book')) return 'Caladea';
  return kDefaultFont;
}

String? _attr(XmlElement? e, String name) => e?.getAttribute(name, namespace: '*') ?? e?.getAttribute('w:$name');

XmlElement? _child(XmlElement? e, String name) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.name.local == name) return c;
  }
  return null;
}

bool _on(XmlElement? e) {
  if (e == null) return false;
  final v = _attr(e, 'val');
  return v == null || !(v == '0' || v == 'false' || v == 'none');
}

/// Importe un fichier Word (.docx) dans le modèle de document de l'application.
/// Reprend le texte, les styles de caractères, les titres, les listes, l'alignement,
/// les tableaux simples, les sauts de page et les marges. Les images ne sont pas reprises.
ImportResult importDocx(Uint8List bytes) {
  Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw ImportException('Ce fichier n’est pas un document Word (.docx) valide. Les anciens fichiers .doc doivent d’abord être enregistrés en .docx dans Word.');
  }
  ArchiveFile? find(String name) {
    for (final f in zip.files) {
      if (f.name == name) return f;
    }
    return null;
  }

  final docFile = find('word/document.xml');
  if (docFile == null) throw ImportException('Ce fichier ne contient pas de document Word lisible.');
  final doc = XmlDocument.parse(utf8.decode(docFile.content as List<int>, allowMalformed: true));

  // Numérotation : numId -> puce ou numéro
  final bulletNum = <String, bool>{};
  final numFile = find('word/numbering.xml');
  if (numFile != null) {
    try {
      final nx = XmlDocument.parse(utf8.decode(numFile.content as List<int>, allowMalformed: true));
      final abstractBullet = <String, bool>{};
      for (final a in nx.findAllElements('abstractNum', namespace: '*')) {
        final id = _attr(a, 'abstractNumId');
        final lvl = _child(a, 'lvl');
        final fmt = _attr(_child(lvl, 'numFmt'), 'val');
        if (id != null) abstractBullet[id] = fmt == 'bullet';
      }
      for (final n in nx.findAllElements('num', namespace: '*')) {
        final id = _attr(n, 'numId');
        final abs = _attr(_child(n, 'abstractNumId'), 'val');
        if (id != null) bulletNum[id] = abstractBullet[abs] ?? true;
      }
    } catch (_) {}
  }

  final body = doc.findAllElements('body', namespace: '*').firstOrNull;
  if (body == null) throw ImportException('Document Word vide ou illisible.');

  final model = DocModel();
  final blocks = <Block>[];
  var images = 0;
  var tables = 0;
  final warnings = <String>[];

  ParaPreset? presetOf(String? style) {
    final s = (style ?? '').toLowerCase().replaceAll(' ', '');
    if (s == 'title' || s == 'titre') return ParaPreset.title;
    if (s == 'heading1' || s == 'titre1') return ParaPreset.heading1;
    if (s == 'heading2' || s == 'titre2') return ParaPreset.heading2;
    if (s == 'heading3' || s == 'titre3') return ParaPreset.heading3;
    return null;
  }

  CharStyle styleOf(XmlElement? rPr, CharStyle base) {
    if (rPr == null) return base;
    final sz = double.tryParse(_attr(_child(rPr, 'sz'), 'val') ?? '');
    final col = _attr(_child(rPr, 'color'), 'val');
    var color = base.color;
    if (col != null && col.length == 6 && col.toLowerCase() != 'auto') {
      color = 0xFF000000 | (int.tryParse(col, radix: 16) ?? 0);
    }
    final fonts = _child(rPr, 'rFonts');
    final u = _child(rPr, 'u');
    return base.copyWith(
      bold: _child(rPr, 'b') != null ? _on(_child(rPr, 'b')) : base.bold,
      italic: _child(rPr, 'i') != null ? _on(_child(rPr, 'i')) : base.italic,
      underline: u != null ? _on(u) : base.underline,
      size: sz != null ? (sz / 2).clamp(6, 96).toDouble() : base.size,
      color: color,
      font: fonts != null ? _font(_attr(fonts, 'ascii') ?? _attr(fonts, 'hAnsi')) : base.font,
    );
  }

  Paragraph? current;
  Paragraph newPara(XmlElement? pPr) {
    final p = Paragraph(runs: []);
    final jc = _attr(_child(pPr, 'jc'), 'val');
    p.align = switch (jc) {
      'center' => ParaAlign.center,
      'right' || 'end' => ParaAlign.right,
      'both' || 'distribute' => ParaAlign.justify,
      _ => ParaAlign.left,
    };
    final sp = _child(pPr, 'spacing');
    final before = double.tryParse(_attr(sp, 'before') ?? '');
    final after = double.tryParse(_attr(sp, 'after') ?? '');
    if (before != null) p.spaceBefore = (before / 20).clamp(0, 60).toDouble();
    p.spaceAfter = after != null ? (after / 20).clamp(0, 60).toDouble() : 6;
    final line = double.tryParse(_attr(sp, 'line') ?? '');
    if (line != null && _attr(sp, 'lineRule') != 'exact' && _attr(sp, 'lineRule') != 'atLeast') {
      p.lineHeight = (line / 240).clamp(1.0, 2.5).toDouble();
    }
    final left = double.tryParse(_attr(_child(pPr, 'ind'), 'left') ?? '');
    if (left != null) p.indent = (left / 20).clamp(0, 200).toDouble();
    final numPr = _child(pPr, 'numPr');
    if (numPr != null) {
      final id = _attr(_child(numPr, 'numId'), 'val');
      if (id != '0') p.list = (bulletNum[id] ?? true) ? ListKind.bullet : ListKind.numbered;
    }
    return p;
  }

  void finish(Paragraph? p, ParaPreset? preset) {
    if (p == null) return;
    if (p.runs.isEmpty) p.runs = [const TextRun('', CharStyle())];
    if (preset != null && preset != ParaPreset.normal) {
      final spaceB = p.spaceBefore, spaceA = p.spaceAfter;
      p.applyPreset(preset);
      if (spaceB > 0) p.spaceBefore = spaceB;
      if (spaceA > 6) p.spaceAfter = spaceA;
    }
    blocks.add(p);
  }

  void readParagraph(XmlElement p) {
    final pPr = _child(p, 'pPr');
    final preset = presetOf(_attr(_child(pPr, 'pStyle'), 'val'));
    final pRunBase = styleOf(_child(pPr, 'rPr'), const CharStyle());
    var para = newPara(pPr);
    for (final r in p.descendantElements.where((e) => e.name.local == 'r')) {
      final st = styleOf(_child(r, 'rPr'), pRunBase);
      for (final c in r.childElements) {
        switch (c.name.local) {
          case 't':
            if (c.innerText.isNotEmpty) para.runs.add(TextRun(c.innerText.replaceAll('\n', ' '), st));
          case 'tab':
            para.runs.add(TextRun('    ', st));
          case 'br' || 'cr':
            if (_attr(c, 'type') == 'page') {
              finish(para, preset);
              blocks.add(PageBreakBlock());
              para = newPara(pPr);
            } else {
              finish(para, preset);
              para = newPara(pPr)..spaceBefore = 0;
              if (blocks.isNotEmpty && blocks.last is Paragraph) (blocks.last as Paragraph).spaceAfter = 0;
            }
          case 'drawing' || 'pict':
            images++;
        }
      }
    }
    // saut de page placé avant le paragraphe
    if (_child(pPr, 'pageBreakBefore') != null && blocks.isNotEmpty && blocks.last is! PageBreakBlock) {
      blocks.add(PageBreakBlock());
    }
    finish(para, preset);
  }

  void readTable(XmlElement t) {
    tables++;
    final rows = <List<List<TextRun>>>[];
    for (final tr in t.childElements.where((e) => e.name.local == 'tr')) {
      final row = <List<TextRun>>[];
      for (final tc in tr.childElements.where((e) => e.name.local == 'tc')) {
        final text = tc.findAllElements('p', namespace: '*').map((p) => p.findAllElements('t', namespace: '*').map((x) => x.innerText).join()).where((s) => s.isNotEmpty).join(' ');
        row.add([TextRun(text.replaceAll('\n', ' '), TableBlock.cellStyle)]);
      }
      if (row.isNotEmpty) rows.add(row);
    }
    if (rows.isEmpty) return;
    final cols = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    for (final r in rows) {
      while (r.length < cols) {
        r.add([const TextRun('', TableBlock.cellStyle)]);
      }
    }
    blocks.add(TableBlock(cells: rows));
  }

  for (final e in body.childElements) {
    switch (e.name.local) {
      case 'p':
        readParagraph(e);
      case 'tbl':
        readTable(e);
      case 'sectPr':
        final pg = _child(e, 'pgMar');
        double mm(String n, double d) => ((double.tryParse(_attr(pg, n) ?? '') ?? d * 20) / 20).clamp(18, 160).toDouble();
        if (pg != null) {
          model.setup
            ..marginTop = mm('top', 56.7)
            ..marginBottom = mm('bottom', 56.7)
            ..marginLeft = mm('left', 70.9)
            ..marginRight = mm('right', 70.9);
        }
        final sz = _child(e, 'pgSz');
        final w = double.tryParse(_attr(sz, 'w') ?? ''), h = double.tryParse(_attr(sz, 'h') ?? '');
        if (w != null && h != null && w > h) model.setup.landscape = true;
    }
  }

  // supprimer les paragraphes vides de fin
  while (blocks.length > 1 && blocks.last is Paragraph && (blocks.last as Paragraph).text.isEmpty) {
    blocks.removeLast();
  }
  if (blocks.isEmpty) blocks.add(Paragraph());
  model.blocks = blocks;
  if (images > 0) warnings.add('$images image(s) du fichier n’ont pas été reprises : réinsérez-les avec le panneau Calques.');
  if (tables > 0) warnings.add('Les tableaux sont repris en texte simple ; vérifiez leur mise en forme.');
  return ImportResult(model, images: images, warnings: warnings);
}

/// Importe un fichier texte brut (.txt, .md) : un paragraphe par ligne non vide.
ImportResult importText(String text) {
  final blocks = <Block>[];
  for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    if (line.isEmpty) continue;
    var p = Paragraph(runs: [TextRun(line.replaceFirst(RegExp(r'^#+\s*'), ''), const CharStyle())]);
    if (line.startsWith('# ')) {
      p.applyPreset(ParaPreset.heading1);
    } else if (line.startsWith('## ')) {
      p.applyPreset(ParaPreset.heading2);
    } else if (line.startsWith('### ')) {
      p.applyPreset(ParaPreset.heading3);
    }
    blocks.add(p);
  }
  if (blocks.isEmpty) throw ImportException('Le fichier est vide.');
  return ImportResult(DocModel(blocks: blocks));
}

ImportResult importFile(String name, Uint8List bytes) {
  final n = name.toLowerCase();
  if (n.endsWith('.docx')) return importDocx(bytes);
  if (n.endsWith('.txt') || n.endsWith('.md')) return importText(utf8.decode(bytes, allowMalformed: true));
  if (n.endsWith('.doc')) throw ImportException('Le format .doc (ancien Word) n’est pas pris en charge. Ouvrez-le dans Word et enregistrez-le en .docx.');
  if (n.endsWith('.pdf')) return importPdf(bytes);
  throw ImportException('Format non pris en charge. Utilisez un fichier Word (.docx), PDF ou texte (.txt).');
}
