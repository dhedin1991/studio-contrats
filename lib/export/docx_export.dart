import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/painting.dart' as fp;

import '../editor/decor.dart' show DecorOp, LineOp, RectOp, designOps;
import '../engine/elements.dart';
import '../engine/layout.dart';
import '../engine/model.dart';

/// Export DOCX modifiable dans Word et les logiciels compatibles.
/// Texte, styles, listes, tableaux, marges, en-tête, pied de page, numérotation et images
/// (flottantes, devant ou derrière le texte, avec rotation et transparence) sont de vrais éléments Word.
/// L'en-tête est reconstruit avec des éléments Word : il est proche du rendu à l'écran sans être identique
/// au pixel près ; le PDF reste la référence visuelle exacte.

/// Nom de police écrit dans le Word exporté pour chaque police du logiciel.
const kWordFontNames = {
  'Carlito': 'Calibri',
  'Caladea': 'Cambria',
  'LiberationSans': 'Arial',
  'LiberationSerif': 'Times New Roman',
  'Lora': 'Lora',
  'EBGaramond': 'EB Garamond',
  'PlayfairDisplay': 'Playfair Display',
  'Montserrat': 'Montserrat',
  'OpenSans': 'Open Sans',
  'LibreBaskerville': 'Libre Baskerville',
  'Gelasio': 'Georgia',
  'Cousine': 'Courier New',
  'Roboto': 'Roboto',
  'NotoSans': 'Noto Sans',
  'NotoSerif': 'Noto Serif',
  'SourceSans3': 'Source Sans 3',
  'SourceSerif4': 'Source Serif 4',
  'FiraSans': 'Fira Sans',
  'LibreFranklin': 'Libre Franklin',
  'Poppins': 'Poppins',
  'Raleway': 'Raleway',
  'Nunito': 'Nunito',
  'PTSerif': 'PT Serif',
  'Merriweather': 'Merriweather',
  'CrimsonPro': 'Crimson Pro',
  'LibreBodoni': 'Libre Bodoni',
  'Cinzel': 'Cinzel',
  'DancingScript': 'Dancing Script',
  'ComicNeue': 'Comic Neue',
  'Anton': 'Anton',
};

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

int _tw(double pt) => (pt * 20).round();
int _emu(double pt) => (pt * 12700).round();
String _hex(int argb) => (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

class _Media {
  _Media(this.name, this.bytes, this.ext, this.w, this.h);
  final String name;
  final Uint8List bytes;
  final String ext;
  final int w, h;
}

/// Une partie du document (corps, en-tête, pied de page) et ses relations d'images.
class _Part {
  _Part(this.file);
  final String file;
  final Map<String, String> rels = {}; // media name -> rId
  String rid(_Media m) => rels.putIfAbsent(m.name, () => 'rIdM${rels.length + 1}');
}

class DocxExporter {
  final Map<String, _Media> _media = {};
  int _docPrId = 1;
  int _z = 100;

  Future<_Media?> _prepare(String key, Uint8List bytes) async {
    final cached = _media[key];
    if (cached != null) return cached;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final img = (await codec.getNextFrame()).image;
      final isPng = bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50;
      final isJpg = bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8;
      Uint8List out = bytes;
      var ext = isPng ? 'png' : isJpg ? 'jpeg' : 'png';
      if (!isPng && !isJpg) {
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        out = d!.buffer.asUint8List();
      }
      final m = _Media('image${_media.length + 1}.$ext', out, ext, img.width, img.height);
      img.dispose();
      return _media[key] = m;
    } catch (_) {
      return null;
    }
  }

  /// Filigrane texte : dessiné en image PNG transparente (modifiable comme image dans Word).
  Future<_Media?> _watermark(DocElement e) async {
    final key = 'wm:${e.id}';
    final c = _media[key];
    if (c != null) return c;
    final tp = fp.TextPainter(
      text: fp.TextSpan(
          text: e.text,
          style: fp.TextStyle(
              fontFamily: kDefaultFont, fontSize: e.fontSize, fontWeight: fp.FontWeight.w700, color: fp.Color(e.colorValue | 0xFF000000))),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    const k = 3.0;
    final w = (tp.width * k).ceil() + 4, h = (tp.height * k).ceil() + 4;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)..scale(k);
    tp.paint(canvas, const ui.Offset(2 / k, 2 / k));
    final img = await rec.endRecording().toImage(w, h);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return _media[key] = _Media('image${_media.length + 1}.png', d!.buffer.asUint8List(), 'png', w, h);
  }

  Future<Uint8List> build(DocModel source, Map<String, Uint8List> assets) async {
    final model = source.resolved();
    final layout = paginate(source);
    final s = model.setup;

    // médias
    final byAsset = <String, _Media>{};
    for (final e in assets.entries) {
      final m = await _prepare(e.key, e.value);
      if (m != null) byAsset[e.key] = m;
    }

    // ancres d'éléments : en-têtes (toutes pages / première page) ou premier paragraphe de la page
    final bodyAnchors = <String, StringBuffer>{}; // blockId -> xml
    final headerAll = _Part('header1.xml'), headerFirst = _Part('header2.xml');
    final footerAll = _Part('footer1.xml'), footerFirst = _Part('footer2.xml');
    final bodyPart = _Part('document.xml');
    final allAnchors = StringBuffer(), firstAnchors = StringBuffer();
    // décor du design (cadres, bandeaux, filets) : formes Word derrière le texte, sur chaque page
    final shapes = _designShapes(model);
    allAnchors.write(shapes);
    firstAnchors.write(shapes);

    for (final e in model.elements) {
      final m = e.kind == ElementKind.watermark ? await _watermark(e) : (e.assetId == null ? null : byAsset[e.assetId]);
      if (m == null) continue;
      switch (e.scope) {
        case PageScope.all:
          allAnchors.write(_anchor(headerAll, m, e, s));
          firstAnchors.write(_anchor(headerFirst, m, e, s));
        case PageScope.first:
          firstAnchors.write(_anchor(headerFirst, m, e, s));
        case PageScope.custom:
          for (final p in e.pages) {
            if (p < 0 || p >= layout.pageCount) continue;
            final first = layout.pages[p].where((it) => it is PlacedText || it is PlacedTable).firstOrNull;
            final id = switch (first) {
              PlacedText t => t.blockId,
              PlacedTable t => t.blockId,
              _ => null,
            };
            if (id != null) (bodyAnchors[id] ??= StringBuffer()).write(_anchor(bodyPart, m, e, s));
          }
      }
    }

    // corps
    final body = StringBuffer();
    var numId = 100;
    var lastNumbered = false;
    var curNum = 0;
    final numberings = <int>[];

    final h = model.header, f = model.footer;
    final hasFirstDiff = (h.showsOn(0) != h.showsOn(1)) ||
        f.showsOn(0) != f.showsOn(1) ||
        firstAnchors.toString() != allAnchors.toString();

    // Sections : un changement du nombre de colonnes ouvre une nouvelle section « continue ».
    var sectionIndex = 0;
    String sectPr(int cols) {
      final sect = StringBuffer('<w:sectPr>');
      if (sectionIndex == 0) {
        sect
          ..write('<w:headerReference w:type="default" r:id="rIdH1"/>')
          ..write('<w:footerReference w:type="default" r:id="rIdF1"/>');
        if (hasFirstDiff) {
          sect.write('<w:headerReference w:type="first" r:id="rIdH2"/><w:footerReference w:type="first" r:id="rIdF2"/>');
        }
      } else {
        sect.write('<w:type w:val="continuous"/>');
      }
      sect
        ..write('<w:pgSz w:w="${_tw(s.pageWidth)}" w:h="${_tw(s.pageHeight)}"${s.landscape ? ' w:orient="landscape"' : ''}/>')
        ..write('<w:pgMar w:top="${_tw(s.marginTop)}" w:right="${_tw(s.marginRight)}" w:bottom="${_tw(s.marginBottom)}" w:left="${_tw(s.marginLeft)}" w:header="${_tw(source.header.topOffset)}" w:footer="${_tw(math.max(14, s.marginBottom / 2 - 6))}" w:gutter="0"/>');
      if (cols > 1) sect.write('<w:cols w:num="$cols" w:space="${_tw(kColumnGap)}"/>');
      if (sectionIndex == 0 && hasFirstDiff) sect.write('<w:titlePg/>');
      sect.write('</w:sectPr>');
      sectionIndex++;
      return sect.toString();
    }

    int colsOf(Block b) => b is Paragraph ? b.columns : 1;
    for (var bi = 0; bi < model.blocks.length; bi++) {
      final b = model.blocks[bi];
      final endsSection = bi + 1 < model.blocks.length && colsOf(model.blocks[bi + 1]) != colsOf(b);
      final endSect = endsSection ? sectPr(colsOf(b)) : '';
      if (b is Paragraph) {
        int? nid;
        if (b.list == ListKind.bullet) {
          nid = 1;
          lastNumbered = false;
        } else if (b.list == ListKind.numbered) {
          if (!lastNumbered) {
            curNum = ++numId;
            numberings.add(curNum);
          }
          nid = curNum;
          lastNumbered = true;
        } else {
          lastNumbered = false;
        }
        body.write(_para(b, nid, anchors: bodyAnchors[b.id]?.toString() ?? '', sect: endSect));
      } else if (b is PageBreakBlock) {
        lastNumbered = false;
        body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
        if (endSect.isNotEmpty) body.write('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/>$endSect</w:pPr></w:p>');
      } else if (b is TableBlock) {
        lastNumbered = false;
        body.write(_table(b, s.contentWidth, bodyAnchors[b.id]?.toString() ?? ''));
        if (endSect.isNotEmpty) body.write('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/>$endSect</w:pPr></w:p>');
      }
    }
    final sect = sectPr(model.blocks.isEmpty ? 1 : colsOf(model.blocks.last));

    const ns =
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture" '
        'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" '
        'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"';

    String wrap(String tag, String inner) => '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:$tag $ns>$inner</w:$tag>';

    final docXml = wrap('document', '<w:body>$body$sect</w:body>');

    // en-têtes et pieds de page
    final hAll = wrap('hdr', await _header(model, byAsset, headerAll, 0 + 1, allAnchors.toString(), pageIndex: 1));
    final hFirst = wrap('hdr', await _header(model, byAsset, headerFirst, 0, firstAnchors.toString(), pageIndex: 0));
    final fAll = wrap('ftr', _footer(model, pageIndex: 1));
    final fFirst = wrap('ftr', _footer(model, pageIndex: 0));

    final archive = Archive();
    void add(String name, String text) {
      final b = utf8.encode(text);
      archive.addFile(ArchiveFile(name, b.length, b));
    }

    String relsFor(_Part p) => '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${[for (final e in p.rels.entries) '<Relationship Id="${e.value}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/${e.key}"/>'].join()}'
        '</Relationships>';

    final ext = {for (final m in _media.values) m.ext};
    add('[Content_Types].xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '${[for (final e in ext) '<Default Extension="$e" ContentType="image/$e"/>'].join()}'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        '<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>'
        '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>'
        '<Override PartName="/word/header2.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>'
        '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
        '<Override PartName="/word/footer2.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        '</Types>');
    add('_rels/.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
        '</Relationships>');
    add('docProps/core.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        '<dc:creator>Studio Contrats</dc:creator></cp:coreProperties>');
    add('word/_rels/document.xml.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rIdS" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '<Relationship Id="rIdN" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>'
        '<Relationship Id="rIdH1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>'
        '<Relationship Id="rIdH2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header2.xml"/>'
        '<Relationship Id="rIdF1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>'
        '<Relationship Id="rIdF2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer2.xml"/>'
        '${[for (final e in bodyPart.rels.entries) '<Relationship Id="${e.value}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/${e.key}"/>'].join()}'
        '</Relationships>');
    add('word/document.xml', docXml);
    add('word/header1.xml', hAll);
    add('word/header2.xml', hFirst);
    add('word/footer1.xml', fAll);
    add('word/footer2.xml', fFirst);
    add('word/_rels/header1.xml.rels', relsFor(headerAll));
    add('word/_rels/header2.xml.rels', relsFor(headerFirst));
    add('word/_rels/footer1.xml.rels', relsFor(footerAll));
    add('word/_rels/footer2.xml.rels', relsFor(footerFirst));
    add('word/styles.xml', _styles());
    add('word/numbering.xml', _numbering(numberings));
    for (final m in _media.values) {
      archive.addFile(ArchiveFile('word/media/${m.name}', m.bytes.length, m.bytes));
    }
    final out = ZipEncoder().encode(archive)!;
    return Uint8List.fromList(out);
  }

  // ---------------------------------------------------------------- styles et numérotation

  String _styles() => '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/><w:sz w:val="22"/><w:szCs w:val="22"/><w:lang w:val="fr-FR"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '<w:style w:type="paragraph" w:styleId="Titre1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="0"/></w:pPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Titre2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="1"/></w:pPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Titre3"><w:name w:val="heading 3"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:outlineLvl w:val="2"/></w:pPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Titre"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/></w:style>'
      '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="108" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:right w:w="108" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>'
      '</w:styles>';

  String _numbering(List<int> numbered) {
    final b = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:abstractNum w:abstractNumId="0"><w:multiLevelType w:val="hybridMultilevel"/><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/><w:lvlJc w:val="left"/><w:pPr><w:ind w:left="440" w:hanging="300"/></w:pPr><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr></w:lvl></w:abstractNum>'
        '<w:abstractNum w:abstractNumId="1"><w:multiLevelType w:val="hybridMultilevel"/><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/><w:lvlJc w:val="left"/><w:pPr><w:ind w:left="440" w:hanging="300"/></w:pPr></w:lvl></w:abstractNum>'
        '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>');
    for (final n in numbered) {
      b.write('<w:num w:numId="$n"><w:abstractNumId w:val="1"/><w:lvlOverride w:ilvl="0"><w:startOverride w:val="1"/></w:lvlOverride></w:num>');
    }
    b.write('</w:numbering>');
    return b.toString();
  }

  // ---------------------------------------------------------------- texte

  String _rpr(CharStyle st) {
    final font = kWordFontNames[st.font] ?? 'Calibri';
    return '<w:rPr><w:rFonts w:ascii="$font" w:hAnsi="$font" w:eastAsia="$font" w:cs="$font"/>'
        '${st.bold ? '<w:b/><w:bCs/>' : ''}${st.italic ? '<w:i/><w:iCs/>' : ''}'
        '${st.strike ? '<w:strike/>' : ''}'
        '${st.underline ? '<w:u w:val="single"/>' : ''}'
        '${st.highlight != 0 ? '<w:shd w:val="clear" w:color="auto" w:fill="${_hex(st.highlight)}"/>' : ''}'
        '<w:color w:val="${_hex(st.color)}"/><w:sz w:val="${(st.size * 2).round()}"/><w:szCs w:val="${(st.size * 2).round()}"/></w:rPr>';
  }

  String _runs(List<TextRun> runs) {
    final b = StringBuffer();
    for (final r in runs) {
      if (r.text.isEmpty) continue;
      final run = '<w:r>${_rpr(r.style)}<w:t xml:space="preserve">${_esc(r.text)}</w:t></w:r>';
      final link = r.style.link;
      if (link != null) {
        b.write('<w:fldSimple w:instr=" HYPERLINK &quot;${_esc(link).replaceAll('"', '&quot;')}&quot; ">$run</w:fldSimple>');
      } else {
        b.write(run);
      }
    }
    return b.toString();
  }

  String _para(Paragraph p, int? numId, {String anchors = '', String sect = ''}) {
    final jc = switch (p.align) {
      ParaAlign.left => 'left',
      ParaAlign.center => 'center',
      ParaAlign.right => 'right',
      ParaAlign.justify => 'both',
    };
    final style = switch (p.preset) {
      ParaPreset.title => 'Titre',
      ParaPreset.heading1 => 'Titre1',
      ParaPreset.heading2 => 'Titre2',
      ParaPreset.heading3 => 'Titre3',
      ParaPreset.normal => null,
    };
    final first = p.runs.isEmpty ? const CharStyle() : p.runs.first.style;
    final b = StringBuffer('<w:p><w:pPr>');
    if (style != null) b.write('<w:pStyle w:val="$style"/>');
    if (p.preset != ParaPreset.normal) b.write('<w:keepNext/>');
    if (numId != null) b.write('<w:numPr><w:ilvl w:val="0"/><w:numId w:val="$numId"/></w:numPr>');
    b.write('<w:spacing w:before="${_tw(p.spaceBefore)}" w:after="${_tw(p.spaceAfter)}" w:line="${(p.lineHeight * 240).round()}" w:lineRule="auto"/>');
    if (p.indent > 0) b.write('<w:ind w:left="${_tw(p.indent + (numId != null ? 22 : 0))}"/>');
    b.write('<w:jc w:val="$jc"/>${_rpr(first)}$sect</w:pPr>');
    if (anchors.isNotEmpty) b.write('<w:r>$anchors</w:r>');
    b.write(_runs(p.runs));
    b.write('</w:p>');
    return b.toString();
  }

  String _table(TableBlock t, double contentW, String anchors) {
    final cols = math.max(1, t.colCount);
    final fr = t.fractions;
    final ws = [for (var i = 0; i < cols; i++) _tw(contentW * (i < fr.length ? fr[i] : 1 / cols))];
    final b = StringBuffer('<w:tbl><w:tblPr><w:tblW w:w="${_tw(contentW)}" w:type="dxa"/><w:tblLayout w:type="fixed"/>');
    if (t.borders) {
      b.write('<w:tblBorders>');
      for (final side in ['top', 'left', 'bottom', 'right', 'insideH', 'insideV']) {
        b.write('<w:$side w:val="single" w:sz="4" w:space="0" w:color="555555"/>');
      }
      b.write('</w:tblBorders>');
    }
    b.write('<w:tblCellMar><w:top w:w="80" w:type="dxa"/><w:left w:w="80" w:type="dxa"/><w:bottom w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>');
    for (var i = 0; i < cols; i++) {
      b.write('<w:gridCol w:w="${ws[i]}"/>');
    }
    b.write('</w:tblGrid>');
    var firstCell = true;
    for (var ri = 0; ri < t.cells.length; ri++) {
      final row = t.cells[ri];
      b.write('<w:tr><w:trPr><w:cantSplit/>${t.headerRow && ri == 0 ? '<w:tblHeader/>' : ''}</w:trPr>');
      for (var ci = 0; ci < row.length; ci++) {
        if (t.isCovered(ri, ci)) continue;
        final cell = row[ci];
        final span = t.spanAt(ri, ci);
        var w = 0;
        for (var k = ci; k < ci + span; k++) {
          w += ws[k < ws.length ? k : ws.length - 1];
        }
        final st = cell.isEmpty ? TableBlock.cellStyle : cell.first.style;
        final fill = t.fillAt(ri, ci);
        final shd = fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="${(fill & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}"/>';
        b.write('<w:tc><w:tcPr><w:tcW w:w="$w" w:type="dxa"/>${span > 1 ? '<w:gridSpan w:val="$span"/>' : ''}$shd</w:tcPr><w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/>${_rpr(st)}</w:pPr>');
        if (firstCell && anchors.isNotEmpty) b.write('<w:r>$anchors</w:r>');
        firstCell = false;
        b.write('${_runs(cell)}</w:p></w:tc>');
      }
      b.write('</w:tr>');
    }
    b.write('</w:tbl><w:p><w:pPr><w:spacing w:before="0" w:after="0"/></w:pPr></w:p>');
    return b.toString();
  }

  // ---------------------------------------------------------------- images

  /// Image flottante ancrée à la page, derrière ou devant le texte.
  String _anchor(_Part part, _Media m, DocElement e, PageSetup s, {bool inline = false}) {
    final r = e.fullPage ? ui.Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight) : e.rect;
    final rid = part.rid(m);
    final id = _docPrId++;
    final alpha = e.opacity < 0.999 ? '<a:alphaModFix amt="${(e.opacity * 100000).round()}"/>' : '';
    // recadrage « remplir la page » (même règle que l'aperçu)
    var crop = '';
    if (e.fullPage && e.kind == ElementKind.image) {
      final sa = m.w / m.h, da = r.width / r.height;
      if (sa > da) {
        final cut = ((1 - da / sa) / 2 * 100000).round();
        crop = '<a:srcRect l="$cut" r="$cut"/>';
      } else {
        final cut = ((1 - sa / da) / 2 * 100000).round();
        crop = '<a:srcRect t="$cut" b="$cut"/>';
      }
    }
    final rot = (e.rotation * 60000).round();
    final cx = _emu(r.width), cy = _emu(r.height);
    final pic = '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="$id" name="${_esc(m.name)}"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="$rid">$alpha</a:blip>$crop<a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm${rot != 0 ? ' rot="$rot"' : ''}><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic>';
    if (inline) {
      return '<w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="$cx" cy="$cy"/><wp:docPr id="$id" name="Image $id"/>$pic</wp:inline></w:drawing>';
    }
    return '<w:drawing><wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" relativeHeight="${_z++}" behindDoc="${e.front ? 0 : 1}" locked="0" layoutInCell="1" allowOverlap="1">'
        '<wp:simplePos x="0" y="0"/><wp:positionH relativeFrom="page"><wp:posOffset>${_emu(r.left)}</wp:posOffset></wp:positionH>'
        '<wp:positionV relativeFrom="page"><wp:posOffset>${_emu(r.top)}</wp:posOffset></wp:positionV>'
        '<wp:extent cx="$cx" cy="$cy"/><wp:effectExtent l="0" t="0" r="0" b="0"/><wp:wrapNone/>'
        '<wp:docPr id="$id" name="${_esc(e.name.isEmpty ? 'Élément $id' : e.name)}"/><wp:cNvGraphicFramePr/>$pic</wp:anchor></w:drawing>';
  }

  // ---------------------------------------------------------------- décor du design

  int _shapeId = 9000;

  /// Rectangles pleins (bandeaux, filets, coins) ancrés à la page, derrière le texte.
  String _designShapes(DocModel m) {
    final ops = designOps(m.setup, m.designId, m.designPalette);
    final b = StringBuffer();
    for (final DecorOp op in ops) {
      double x, y, w, h;
      int color;
      if (op is RectOp) {
        x = op.rect.left;
        y = op.rect.top;
        w = op.rect.width;
        h = op.rect.height;
        color = op.colorValue;
      } else if (op is LineOp) {
        final horizontal = (op.a.dy - op.b.dy).abs() < 0.01;
        final vertical = (op.a.dx - op.b.dx).abs() < 0.01;
        if (!horizontal && !vertical) continue;
        final th = math.max(0.5, op.width);
        x = horizontal ? math.min(op.a.dx, op.b.dx) : op.a.dx - th / 2;
        y = horizontal ? op.a.dy - th / 2 : math.min(op.a.dy, op.b.dy);
        w = horizontal ? (op.a.dx - op.b.dx).abs() : th;
        h = horizontal ? th : (op.a.dy - op.b.dy).abs();
        color = op.colorValue;
      } else {
        continue;
      }
      final id = _shapeId++;
      b.write('<mc:AlternateContent><mc:Choice Requires="wps"><w:drawing>'
          '<wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" relativeHeight="${id - 8000}" behindDoc="1" locked="0" layoutInCell="1" allowOverlap="1">'
          '<wp:simplePos x="0" y="0"/><wp:positionH relativeFrom="page"><wp:posOffset>${_emu(x)}</wp:posOffset></wp:positionH>'
          '<wp:positionV relativeFrom="page"><wp:posOffset>${_emu(y)}</wp:posOffset></wp:positionV>'
          '<wp:extent cx="${_emu(w)}" cy="${_emu(h)}"/><wp:effectExtent l="0" t="0" r="0" b="0"/><wp:wrapNone/>'
          '<wp:docPr id="$id" name="Décor $id"/><wp:cNvGraphicFramePr/>'
          '<a:graphic><a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"><wps:wsp><wps:cNvSpPr/>'
          '<wps:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${_emu(w)}" cy="${_emu(h)}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom>'
          '<a:solidFill><a:srgbClr val="${_hex(color)}"/></a:solidFill><a:ln><a:noFill/></a:ln></wps:spPr><wps:bodyPr/></wps:wsp></a:graphicData></a:graphic>'
          '</wp:anchor></w:drawing></mc:Choice></mc:AlternateContent>');
    }
    return b.toString();
  }

  // ---------------------------------------------------------------- en-tête et pied de page

  Future<String> _header(DocModel model, Map<String, _Media> byAsset, _Part part, int _, String anchors,
      {required int pageIndex}) async {
    final h = model.header;
    final b = StringBuffer();
    final shows = h.showsOn(pageIndex);
    final color = _hex(h.colorValue);
    final band = h.template == 2;
    final fg = band ? 'FFFFFF' : color;
    if (shows) {
      final logo = h.logoAssetId == null ? null : byAsset[h.logoAssetId];
      final al = switch (h.template) { 1 => 'center', 2 => 'right', 3 => 'left', _ => 'right' };
      String logoRun() {
        if (logo == null) return '';
        final lh = h.logoSize, lw = lh * logo.w / logo.h;
        final e = DocElement(id: 'logo', kind: ElementKind.image, w: lw, h: lh);
        return '<w:r>${_anchor(part, logo, e, model.setup, inline: true)}</w:r>';
      }

      final lines = h.lines;
      final shade = band ? '<w:shd w:val="clear" w:color="auto" w:fill="$color"/>' : '';
      if (logo != null) {
        b.write('<w:p><w:pPr><w:spacing w:before="0" w:after="60"/>$shade<w:jc w:val="${h.template == 1 ? 'center' : 'left'}"/></w:pPr>${logoRun()}</w:p>');
      }
      for (var i = 0; i < lines.length; i++) {
        final company = i == 0 && h.company.trim().isNotEmpty;
        final st = CharStyle(bold: company, size: company ? h.fontSize + 3 : h.fontSize, color: band ? 0xFFFFFFFF : h.colorValue);
        final last = i == lines.length - 1;
        final rule = last && h.showRule && !band ? '<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="4" w:color="$color"/></w:pBdr>' : '';
        b.write('<w:p><w:pPr>$rule<w:spacing w:before="0" w:after="0" w:line="${(1.3 * 240).round()}" w:lineRule="auto"/>$shade<w:jc w:val="$al"/></w:pPr>${_runs([TextRun(lines[i], st)])}</w:p>');
      }
      assert(fg.isNotEmpty);
    }
    // ancres des éléments « toutes pages » / « première page »
    if (anchors.isNotEmpty) b.write('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/></w:pPr><w:r>$anchors</w:r></w:p>');
    if (b.isEmpty) b.write('<w:p/>');
    return b.toString();
  }

  String _footer(DocModel model, {required int pageIndex}) {
    final f = model.footer;
    final b = StringBuffer();
    if (f.showsOn(pageIndex)) {
      final jc = switch (f.align) { 0 => 'left', 2 => 'right', _ => 'center' };
      for (var i = 0; i < f.lines.length; i++) {
        final rule = i == 0 && f.showRule ? '<w:pBdr><w:top w:val="single" w:sz="4" w:space="4" w:color="${_hex(f.colorValue)}"/></w:pBdr>' : '';
        b.write('<w:p><w:pPr>$rule<w:spacing w:before="0" w:after="0"/><w:jc w:val="$jc"/></w:pPr>'
            '${_runs([TextRun(f.lines[i], CharStyle(size: f.fontSize, color: f.colorValue))])}</w:p>');
      }
    }
    if (model.setup.showPageNumbers) {
      const st = CharStyle(size: 9, color: 0xFF666666);
      final rpr = _rpr(st);
      b.write('<w:p><w:pPr><w:spacing w:before="60" w:after="0"/><w:jc w:val="center"/></w:pPr>'
          '<w:r>$rpr<w:t xml:space="preserve">Page </w:t></w:r>'
          '<w:r>$rpr<w:fldChar w:fldCharType="begin"/></w:r><w:r>$rpr<w:instrText xml:space="preserve"> PAGE </w:instrText></w:r><w:r>$rpr<w:fldChar w:fldCharType="separate"/></w:r><w:r>$rpr<w:t>1</w:t></w:r><w:r>$rpr<w:fldChar w:fldCharType="end"/></w:r>'
          '<w:r>$rpr<w:t xml:space="preserve"> / </w:t></w:r>'
          '<w:r>$rpr<w:fldChar w:fldCharType="begin"/></w:r><w:r>$rpr<w:instrText xml:space="preserve"> NUMPAGES </w:instrText></w:r><w:r>$rpr<w:fldChar w:fldCharType="separate"/></w:r><w:r>$rpr<w:t>1</w:t></w:r><w:r>$rpr<w:fldChar w:fldCharType="end"/></w:r></w:p>');
    }
    if (b.isEmpty) b.write('<w:p/>');
    return b.toString();
  }
}
