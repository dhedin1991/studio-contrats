import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../engine/layout.dart';
import '../engine/model.dart';
import 'pdf_import.dart';

/// Image trouvée dans un fichier importé, avec sa place sur la page (en points).
class ImportedImage {
  ImportedImage({
    required this.bytes,
    required this.name,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.page,
    this.behind = false,
    this.rotation = 0,
    this.opacity = 1,
  });

  final Uint8List bytes;
  final String name;
  double x, y, w, h;

  /// Page (0 = première) ; null = répétée sur toutes les pages (en-tête, pied de page).
  int? page;
  bool behind;
  double rotation;
  double opacity;
}

/// Résultat d'une importation : le document, ses images et ce qui n'a pas pu être repris.
const _wordHighlights = {
  'yellow': 0xFFFFF176, 'green': 0xFFA5D6A7, 'cyan': 0xFF80DEEA, 'magenta': 0xFFF48FB1, 'red': 0xFFEF9A9A,
  'blue': 0xFF90CAF9, 'lightgray': 0xFFE0E0E0, 'darkyellow': 0xFFFFE082,
};

class ImportResult {
  ImportResult(this.model, {this.images = const [], this.skippedImages = 0, this.warnings = const []});

  final DocModel model;
  final List<ImportedImage> images;
  final int skippedImages;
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
  if (n.contains('georgia')) return 'Gelasio';
  if (n.contains('courier') || n.contains('consolas') || n.contains('lucida console') || n.contains('mono')) return 'Cousine';
  if (n.contains('century gothic') || n.contains('avant garde')) return 'Poppins';
  if (n.contains('comic')) return 'ComicNeue';
  if (n.contains('impact')) return 'Anton';
  if (n.contains('bodoni')) return 'LibreBodoni';
  if (n.contains('franklin')) return 'LibreFranklin';
  if (n.contains('trebuchet')) return 'FiraSans';
  if (n.contains('trajan') || n.contains('copperplate')) return 'Cinzel';
  if (n.contains('brush') || n.contains('script') || n.contains('handwriting') || n.contains('lucida calligraphy')) return 'DancingScript';
  if (n.contains('roboto')) return 'Roboto';
  if (n.contains('noto sans')) return 'NotoSans';
  if (n.contains('noto serif')) return 'NotoSerif';
  if (n.contains('source sans')) return 'SourceSans3';
  if (n.contains('source serif')) return 'SourceSerif4';
  if (n.contains('raleway')) return 'Raleway';
  if (n.contains('nunito')) return 'Nunito';
  if (n.contains('pt serif')) return 'PTSerif';
  if (n.contains('merriweather')) return 'Merriweather';
  if (n.contains('crimson')) return 'CrimsonPro';
  if (n.contains('garamond')) return 'EBGaramond';
  if (n.trim().startsWith('lora')) return 'Lora';
  if (n.contains('playfair')) return 'PlayfairDisplay';
  if (n.contains('montserrat')) return 'Montserrat';
  if (n.contains('open sans') || n.contains('opensans')) return 'OpenSans';
  if (n.contains('baskerville')) return 'LibreBaskerville';
  if (n.contains('times') || n.contains('serif') && !n.contains('sans')) return 'LiberationSerif';
  if (n.contains('arial') || n.contains('helvetica') || n.contains('verdana') || n.contains('tahoma')) return 'LiberationSans';
  if (n.contains('cambria') || n.contains('palatino') || n.contains('book')) return 'Caladea';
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

const _emu = 12700.0;

XmlElement? _desc(XmlElement? e, String name) {
  if (e == null) return null;
  for (final d in e.descendantElements) {
    if (d.name.local == name) return d;
  }
  return null;
}

Map<String, String> _rels(Archive zip, String path) {
  for (final f in zip.files) {
    if (f.name == path) {
      final x = XmlDocument.parse(utf8.decode(f.content as List<int>, allowMalformed: true));
      return {
        for (final r in x.findAllElements('Relationship', namespace: '*'))
          if (r.getAttribute('Id') != null && r.getAttribute('Target') != null) r.getAttribute('Id')!: r.getAttribute('Target')!
      };
    }
  }
  return {};
}

Uint8List? _media(Archive zip, String target) {
  var t = target.replaceFirst(RegExp(r'^/'), '');
  if (!t.startsWith('word/')) t = 'word/${t.replaceFirst(RegExp(r'^\.\./'), '')}';
  for (final f in zip.files) {
    if (f.name == t && f.isFile) return Uint8List.fromList(f.content as List<int>);
  }
  return null;
}

/// Un dessin Word en attente de position (calculée après la mise en page).
class _Draw {
  _Draw(this.img, {required this.inline, this.blockId, this.hFrom, this.vFrom, this.hOff = 0, this.vOff = 0, this.hAlign, this.vAlign, this.part = 'body', this.jc});

  final ImportedImage img;
  final bool inline;
  final String? blockId;
  final String? hFrom, vFrom, hAlign, vAlign;
  final double hOff, vOff;
  final String part; // body, header, footer
  final String? jc;
}

/// Importe un fichier Word (.docx) dans le modèle de document de l'application.
/// Reprend le texte, les styles de caractères, les titres, les listes, l'alignement,
/// les tableaux simples, les sauts de page et les marges. Les images (logos, cachets, signatures, fonds) sont reprises comme éléments déplaçables.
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
  var skipped = 0;
  var tables = 0;
  final bodyRels = _rels(zip, 'word/_rels/document.xml.rels');
  final draws = <_Draw>[];

  /// Lit les dessins d'un paragraphe ; retourne la hauteur des images en ligne.
  double readDrawings(XmlElement p, Map<String, String> rels, String part, String blockId, String? jc) {
    var inlineH = 0.0;
    for (final d in p.descendantElements.where((e) => e.name.local == 'drawing')) {
      if (d.ancestorElements.any((a) => a.name.local == 'Fallback')) continue;
      XmlElement? host;
      for (final c in d.childElements) {
        if (c.name.local == 'inline' || c.name.local == 'anchor') host = c;
      }
      final blip = _desc(host, 'blip');
      final ext = host == null ? null : _child(host, 'extent');
      final rid = blip?.getAttribute('embed', namespace: '*');
      if (host == null || blip == null || ext == null || rid == null || rels[rid] == null) {
        skipped++;
        continue;
      }
      final bytes = _media(zip, rels[rid]!);
      final w = (double.tryParse(ext.getAttribute('cx') ?? '') ?? 0) / _emu;
      final h = (double.tryParse(ext.getAttribute('cy') ?? '') ?? 0) / _emu;
      final name = rels[rid]!.split('/').last;
      final lower = name.toLowerCase();
      if (bytes == null || w < 2 || h < 2 || !(lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg') || lower.endsWith('.gif') || lower.endsWith('.webp') || lower.endsWith('.bmp'))) {
        skipped++;
        continue;
      }
      final alpha = double.tryParse(_desc(blip, 'alphaModFix')?.getAttribute('amt') ?? '');
      final rot = double.tryParse(_desc(host, 'xfrm')?.getAttribute('rot') ?? '');
      final img = ImportedImage(
        bytes: bytes,
        name: name.replaceFirst(RegExp(r'\.[^.]+$'), ''),
        x: 0,
        y: 0,
        w: w,
        h: h,
        behind: host.name.local == 'anchor' && host.getAttribute('behindDoc') == '1',
        opacity: alpha == null ? 1 : (alpha / 100000).clamp(0.05, 1).toDouble(),
        rotation: rot == null ? 0 : rot / 60000,
      );
      if (host.name.local == 'inline') {
        draws.add(_Draw(img, inline: true, blockId: blockId, part: part, jc: jc));
        inlineH = inlineH > h ? inlineH : h;
      } else {
        final ph = _child(host, 'positionH'), pv = _child(host, 'positionV');
        draws.add(_Draw(img,
            inline: false,
            blockId: blockId,
            part: part,
            hFrom: ph?.getAttribute('relativeFrom'),
            vFrom: pv?.getAttribute('relativeFrom'),
            hOff: (double.tryParse(_child(ph, 'posOffset')?.innerText ?? '') ?? 0) / _emu,
            vOff: (double.tryParse(_child(pv, 'posOffset')?.innerText ?? '') ?? 0) / _emu,
            hAlign: _child(ph, 'align')?.innerText,
            vAlign: _child(pv, 'align')?.innerText));
      }
    }
    return inlineH;
  }
  final warnings = <String>[];

  ParaPreset? presetOf(String? style) {
    final s = (style ?? '').toLowerCase().replaceAll(' ', '');
    if (s == 'title' || s == 'titre') return ParaPreset.title;
    if (s == 'heading1' || s == 'titre1') return ParaPreset.heading1;
    if (s == 'heading2' || s == 'titre2') return ParaPreset.heading2;
    if (s == 'heading3' || s == 'titre3') return ParaPreset.heading3;
    return null;
  }

  /// Surlignage Word (<w:highlight>) ou trame de fond (<w:shd w:fill>) d'un passage.
  int? _highlightOf(XmlElement rPr) {
    final h = _attr(_child(rPr, 'highlight'), 'val');
    if (h != null) return h == 'none' ? 0 : _wordHighlights[h] ?? 0xFFFFF176;
    final fill = _attr(_child(rPr, 'shd'), 'fill');
    if (fill != null && fill.length == 6 && fill.toLowerCase() != 'auto' && fill.toLowerCase() != 'ffffff') {
      return 0xFF000000 | (int.tryParse(fill, radix: 16) ?? 0);
    }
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
      strike: _child(rPr, 'strike') != null ? _on(_child(rPr, 'strike')) : base.strike,
      highlight: _highlightOf(rPr) ?? base.highlight,
      size: sz != null ? (sz / 2).clamp(6, 96).toDouble() : base.size,
      color: color,
      font: fonts != null ? _font(_attr(fonts, 'ascii') ?? _attr(fonts, 'hAnsi')) : base.font,
    );
  }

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
    String? linkOf(XmlElement r) {
      for (final a in r.ancestorElements) {
        if (identical(a, p)) break;
        String? url;
        if (a.name.local == 'hyperlink') {
          final rid = a.getAttribute('id', namespace: '*');
          url = rid == null ? null : bodyRels[rid];
        } else if (a.name.local == 'fldSimple') {
          url = RegExp(r'HYPERLINK\s+"([^"]+)"').firstMatch(a.getAttribute('instr', namespace: '*') ?? a.getAttribute('w:instr') ?? '')?.group(1);
        }
        if (url != null) {
          final n = normalizeLink(url);
          if (n != null) return n;
        }
      }
      return null;
    }

    for (final r in p.descendantElements.where((e) => e.name.local == 'r')) {
      var st = styleOf(_child(r, 'rPr'), pRunBase);
      final lk = linkOf(r);
      if (lk != null) st = st.copyWith(link: lk, color: kLinkColor, underline: true);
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
          case 'pict' || 'object':
            skipped++;
        }
      }
    }
    // saut de page placé avant le paragraphe
    if (_child(pPr, 'pageBreakBefore') != null && blocks.isNotEmpty && blocks.last is! PageBreakBlock) {
      blocks.add(PageBreakBlock());
    }
    final firstId = para.id;
    final jc = _attr(_child(pPr, 'jc'), 'val');
    final before = draws.length;
    final inlineH = readDrawings(p, bodyRels, 'body', firstId, jc);
    if (inlineH > 0) {
      // l'image en ligne occupe sa propre bande : le texte suit en dessous
      final spacer = Paragraph(runs: [const TextRun('', CharStyle(size: 1))], spaceAfter: inlineH + 4, lineHeight: 1.0);
      for (var i = before; i < draws.length; i++) {
        final d = draws[i];
        if (d.inline) {
          draws[i] = _Draw(d.img, inline: true, blockId: spacer.id, part: 'body', jc: jc);
        }
      }
      blocks.add(spacer);
      if (para.text.isEmpty) return;
    }
    finish(para, preset);
  }

  void readTable(XmlElement t) {
    tables++;
    final rows = <List<List<TextRun>>>[];
    final spans = <String, int>{};
    for (final tr in t.childElements.where((e) => e.name.local == 'tr')) {
      final row = <List<TextRun>>[];
      for (final tc in tr.childElements.where((e) => e.name.local == 'tc')) {
        final text = tc.findAllElements('p', namespace: '*').map((p) => p.findAllElements('t', namespace: '*').map((x) => x.innerText).join()).where((s) => s.isNotEmpty).join(' ');
        final gs = int.tryParse(_attr(_child(_child(tc, 'tcPr'), 'gridSpan'), 'val') ?? '') ?? 1;
        if (gs > 1) spans['${rows.length}:${row.length}'] = gs;
        row.add([TextRun(text.replaceAll('\n', ' '), TableBlock.cellStyle)]);
        for (var k = 1; k < gs; k++) {
          row.add([const TextRun('', TableBlock.cellStyle)]);
        }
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
    spans.removeWhere((k, v) => int.parse(k.split(':')[1]) + v > cols);
    blocks.add(TableBlock(cells: rows, spans: spans));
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
        // images des en-têtes et pieds de page (modèle par défaut)
        for (final ref in e.childElements.where((c) => c.name.local == 'headerReference' || c.name.local == 'footerReference')) {
          if ((ref.getAttribute('type') ?? 'default') != 'default') continue;
          final rid = ref.getAttribute('id', namespace: '*');
          final target = rid == null ? null : bodyRels[rid];
          if (target == null) continue;
          final partPath = 'word/${target.replaceFirst(RegExp(r'^/?(word/)?'), '')}';
          ArchiveFile? pf;
          for (final f in zip.files) {
            if (f.name == partPath) pf = f;
          }
          if (pf == null) continue;
          try {
            final px = XmlDocument.parse(utf8.decode(pf.content as List<int>, allowMalformed: true));
            final prels = _rels(zip, 'word/_rels/${partPath.split('/').last}.rels');
            final kind = ref.name.local == 'headerReference' ? 'header' : 'footer';
            for (final pp in px.findAllElements('p', namespace: '*')) {
              readDrawings(pp, prels, kind, '', _attr(_child(_child(pp, 'pPr'), 'jc'), 'val'));
            }
          } catch (_) {}
        }
    }
  }

  // supprimer les paragraphes vides de fin
  while (blocks.length > 1 && blocks.last is Paragraph && (blocks.last as Paragraph).text.isEmpty) {
    blocks.removeLast();
  }
  if (blocks.isEmpty) blocks.add(Paragraph());
  model.blocks = blocks;
  final images = _placeDrawings(model, draws);
  if (skipped > 0) warnings.add('$skipped image(s) ou objet(s) du fichier (formats spéciaux, formes, images dans un tableau) n’ont pas été repris.');
  if (images.isNotEmpty) warnings.add('${images.length} image(s) reprise(s) : elles se déplacent, se redimensionnent et se suppriment comme les autres images.');
  if (tables > 0) warnings.add('Les tableaux sont repris en texte simple ; vérifiez leur mise en forme.');
  return ImportResult(model, images: images, skippedImages: skipped, warnings: warnings);
}

/// Calcule la page et la position de chaque dessin d'après la mise en page du document.
List<ImportedImage> _placeDrawings(DocModel model, List<_Draw> draws) {
  if (draws.isEmpty) return const [];
  final layout = paginate(model);
  final s = model.setup;
  final pos = <String, (int, double, double)>{}; // blockId -> page, top, left
  for (var pi = 0; pi < layout.pages.length; pi++) {
    for (final pl in layout.pages[pi]) {
      if (pl is PlacedText && !pos.containsKey(pl.blockId)) pos[pl.blockId] = (pi, pl.rect.top, pl.rect.left);
    }
  }
  final out = <ImportedImage>[];
  final inlineX = <String, double>{};
  for (final d in draws) {
    final img = d.img;
    final fixed = d.part != 'body';
    final p = fixed ? null : pos[d.blockId];
    if (!fixed && p == null) continue;
    double x, y;
    if (d.inline) {
      if (fixed) {
        y = d.part == 'header' ? 18 : s.pageHeight - img.h - 18;
      } else {
        y = p!.$2;
      }
      final key = '${d.part}/${d.blockId}';
      final cursor = inlineX[key] ?? 0;
      final avail = s.contentWidth;
      final startX = switch (d.jc) {
        'center' => s.marginLeft + (avail - img.w) / 2,
        'right' || 'end' => s.marginLeft + avail - img.w,
        _ => s.marginLeft + cursor,
      };
      x = startX;
      inlineX[key] = cursor + img.w + 6;
    } else {
      final pageRel = d.hFrom == 'page';
      x = switch (d.hAlign) {
        'center' => (pageRel ? s.pageWidth : s.contentWidth) / 2 - img.w / 2 + (pageRel ? 0 : s.marginLeft),
        'right' => pageRel ? s.pageWidth - img.w : s.marginLeft + s.contentWidth - img.w,
        'left' => pageRel ? 0 : s.marginLeft,
        _ => (pageRel ? 0 : s.marginLeft) + d.hOff,
      };
      final vPage = d.vFrom == 'page';
      final vPara = d.vFrom == 'paragraph' || d.vFrom == 'line';
      final base = vPage ? 0.0 : (vPara ? (p?.$2 ?? s.marginTop) : s.marginTop);
      final area = vPage ? s.pageHeight : s.pageHeight - s.marginTop - s.marginBottom;
      y = switch (d.vAlign) {
        'center' => base + area / 2 - img.h / 2,
        'bottom' => base + area - img.h,
        'top' => base,
        _ => base + d.vOff,
      };
    }
    img
      ..x = x.clamp(-img.w * 0.5, s.pageWidth - img.w * 0.5).toDouble()
      ..y = y.clamp(-img.h * 0.5, s.pageHeight - img.h * 0.5).toDouble()
      ..page = fixed ? null : p!.$1;
    out.add(img);
  }
  return out;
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

Future<ImportResult> importFile(String name, Uint8List bytes) async {
  final n = name.toLowerCase();
  if (n.endsWith('.docx')) return importDocx(bytes);
  if (n.endsWith('.txt') || n.endsWith('.md')) return importText(utf8.decode(bytes, allowMalformed: true));
  if (n.endsWith('.doc')) throw ImportException('Le format .doc (ancien Word) n’est pas pris en charge. Ouvrez-le dans Word et enregistrez-le en .docx.');
  if (n.endsWith('.pdf')) return importPdf(bytes);
  throw ImportException('Format non pris en charge. Utilisez un fichier Word (.docx), PDF ou texte (.txt).');
}
