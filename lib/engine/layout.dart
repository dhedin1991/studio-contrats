import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'model.dart';

/// Moteur de mise en page : découpe un [DocModel] en pages A4.
/// Le même résultat sert à l'aperçu et (plus tard) aux exports PDF / DOCX.

const double kListIndent = 22;
const double kCellPadding = 4;
const double kMinRowHeight = 20;

/// [map] : transformation de couleur pour l'affichage seul (papier sombre) ; jamais utilisée pour les exports.
TextStyle toTextStyle(CharStyle s, {double lineHeight = 1.15, Color Function(Color)? map}) => TextStyle(
      fontFamily: s.font,
      fontSize: s.size,
      fontWeight: s.bold ? FontWeight.w700 : FontWeight.w400,
      fontStyle: s.italic ? FontStyle.italic : FontStyle.normal,
      decoration: s.underline || s.strike
          ? TextDecoration.combine([if (s.underline) TextDecoration.underline, if (s.strike) TextDecoration.lineThrough])
          : TextDecoration.none,
      backgroundColor: s.highlight != 0 ? (map?.call(Color(s.highlight)) ?? Color(s.highlight)) : null,
      color: map?.call(Color(s.color)) ?? Color(s.color),
      height: lineHeight,
      leadingDistribution: TextLeadingDistribution.even,
    );

TextAlign toTextAlign(ParaAlign a) => switch (a) {
      ParaAlign.left => TextAlign.left,
      ParaAlign.center => TextAlign.center,
      ParaAlign.right => TextAlign.right,
      ParaAlign.justify => TextAlign.justify,
    };

/// Construit un TextPainter identique pour la mise en page et le dessin.
TextPainter buildPainter(
  List<TextRun> runs, {
  required double width,
  ParaAlign align = ParaAlign.left,
  double lineHeight = 1.15,
  Color Function(Color)? map,
}) {
  final hasText = runs.any((r) => r.text.isNotEmpty);
  final base = runs.isEmpty ? const CharStyle() : runs.first.style;
  final span = hasText
      ? TextSpan(children: [
          for (final r in runs)
            if (r.text.isNotEmpty)
              TextSpan(text: r.text, style: toTextStyle(r.style, lineHeight: lineHeight, map: map))
        ])
      : TextSpan(text: ' ', style: toTextStyle(base, lineHeight: lineHeight, map: map));
  final tp = TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textAlign: toTextAlign(align),
  );
  final w = math.max(1.0, width);
  tp.layout(minWidth: w, maxWidth: w);
  return tp;
}

List<TextRun> sliceRuns(List<TextRun> runs, int start, int end) {
  final out = <TextRun>[];
  var pos = 0;
  for (final r in runs) {
    final rs = pos;
    final re = pos + r.text.length;
    pos = re;
    final a = math.max(start, rs);
    final b = math.min(end, re);
    if (a < b) out.add(TextRun(r.text.substring(a - rs, b - rs), r.style));
  }
  if (out.isEmpty) {
    out.add(TextRun('', runs.isEmpty ? const CharStyle() : runs.first.style));
  }
  return out;
}

abstract class Placed {
  const Placed(this.rect);

  final Rect rect;
}

class PlacedText extends Placed {
  const PlacedText({
    required Rect rect,
    required this.runs,
    required this.align,
    required this.lineHeight,
    required this.blockId,
    this.marker,
    this.markerStyle,
    this.continues = false,
  }) : super(rect);

  final List<TextRun> runs;
  final ParaAlign align;
  final double lineHeight;
  final String blockId;
  final String? marker;
  final CharStyle? markerStyle;

  /// Le paragraphe continue sur la page suivante.
  final bool continues;

  String get text => runs.map((r) => r.text).join();
}

class PlacedCell {
  const PlacedCell(this.rect, this.runs, this.row, this.col, {this.fill});

  /// Couleur de fond (ARGB) ou null.
  final int? fill;

  final Rect rect;
  final List<TextRun> runs;
  final int row;
  final int col;
}

class PlacedTable extends Placed {
  const PlacedTable({
    required Rect rect,
    required this.cells,
    required this.borders,
    required this.blockId,
  }) : super(rect);

  final List<PlacedCell> cells;
  final bool borders;
  final String blockId;
}

class LayoutResult {
  const LayoutResult(this.pages, this.setup);

  final List<List<Placed>> pages;
  final PageSetup setup;

  int get pageCount => pages.length;
}

LayoutResult paginate(DocModel source) {
  final doc = source.resolved();
  final s = doc.setup;
  final left = s.marginLeft;
  final contentW = s.contentWidth;
  final footerReserve = doc.footer.enabled && doc.footer.lines.isNotEmpty ? doc.footer.reserve : 0.0;
  final bottom = s.pageHeight - math.max(s.marginBottom, footerReserve);

  /// Haut de la zone de texte : sous l'en-tête quand il s'affiche sur cette page.
  double topFor(int pageIndex) =>
      doc.header.showsOn(pageIndex) ? math.max(s.marginTop, doc.header.bottom) : s.marginTop;

  final pages = <List<Placed>>[[]];
  var y = topFor(0);
  var atTop = true;
  var numbered = 0;

  void newPage() {
    pages.add([]);
    y = topFor(pages.length - 1);
    atTop = true;
  }

  for (final block in doc.blocks) {
    if (block is! Paragraph) numbered = 0;

    if (block is PageBreakBlock) {
      newPage();
      continue;
    }

    if (block is Paragraph) {
      String? marker;
      if (block.list == ListKind.numbered) {
        numbered++;
        marker = '$numbered.';
      } else {
        numbered = 0;
        if (block.list == ListKind.bullet) marker = '•';
      }
      final indentX = block.indent + (block.list == ListKind.none ? 0 : kListIndent);
      final width = contentW - indentX;
      final tp = buildPainter(block.runs,
          width: width, align: block.align, lineHeight: block.lineHeight);
      final lines = tp.computeLineMetrics();
      final n = lines.length;
      final tops = List<double>.filled(n + 1, 0);
      for (var i = 0; i < n; i++) {
        tops[i + 1] = tops[i] + lines[i].height;
      }
      final total = block.text.length;
      int lineStart(int i) {
        if (i <= 0) return 0;
        if (i >= n) return total;
        final pos = tp.getPositionForOffset(Offset(1, tops[i] + lines[i].height / 2));
        return tp.getLineBoundary(pos).start.clamp(0, total);
      }

      // Un titre ne reste jamais seul en bas de page : il passe avec le début du texte qui suit.
      if (block.preset != ParaPreset.normal && !atTop && bottom - y < block.spaceBefore + tops[n] + block.spaceAfter + 48) {
        newPage();
      }
      if (!atTop) y += block.spaceBefore;
      var a = 0;
      while (a < n) {
        final avail = bottom - y;
        var fit = 0;
        var h = 0.0;
        while (a + fit < n && h + lines[a + fit].height <= avail + 0.01) {
          h += lines[a + fit].height;
          fit++;
        }
        final remaining = n - a;
        if (fit < remaining) {
          // Lignes veuves / orphelines : au moins 2 lignes de chaque côté si possible.
          if (n >= 4) {
            if (remaining - fit == 1) fit--;
            if (a == 0 && fit == 1) fit = 0;
          }
          if (fit <= 0) {
            if (atTop) {
              fit = 1;
            } else {
              newPage();
              continue;
            }
          }
          h = tops[a + fit] - tops[a];
        }
        final startChar = lineStart(a);
        final endChar = lineStart(a + fit);
        final first = a == 0;
        pages.last.add(PlacedText(
          rect: Rect.fromLTWH(left + indentX, y, width, h),
          runs: sliceRuns(block.runs, startChar, endChar),
          align: block.align,
          lineHeight: block.lineHeight,
          blockId: block.id,
          marker: first ? marker : null,
          markerStyle: first ? block.runs.first.style : null,
          continues: a + fit < n,
        ));
        y += h;
        atTop = false;
        a += fit;
        if (a < n) newPage();
      }
      y += block.spaceAfter;
      continue;
    }

    if (block is TableBlock) {
      final cols = block.colCount;
      final fr = block.fractions;
      final colWs = [for (final f in fr) contentW * f];
      final colX = <double>[];
      var accX = 0.0;
      for (final cw in colWs) {
        colX.add(accX);
        accX += cw;
      }
      var curCells = <PlacedCell>[];
      var fragTop = y;
      double spanW(int r, int c) {
        var w = 0.0;
        for (var k = c; k < c + block.spanAt(r, c); k++) {
          w += colWs[k];
        }
        return w;
      }

      void flush() {
        if (curCells.isNotEmpty) {
          pages.last.add(PlacedTable(
            rect: Rect.fromLTWH(left, fragTop, contentW, y - fragTop),
            cells: curCells,
            borders: block.borders,
            blockId: block.id,
          ));
        }
        curCells = [];
      }

      for (var r = 0; r < block.rowCount; r++) {
        var rowH = kMinRowHeight;
        for (var c = 0; c < cols; c++) {
          if (block.isCovered(r, c)) continue;
          final tp = buildPainter(block.cells[r][c], width: spanW(r, c) - 2 * kCellPadding);
          rowH = math.max(rowH, tp.height + 2 * kCellPadding);
        }
        if (y + rowH > bottom + 0.01 && !atTop) {
          flush();
          newPage();
          fragTop = y;
          // L'en-tête du tableau est répété en haut de la page suivante.
          if (block.headerRow && r > 0) {
            var hh = kMinRowHeight;
            for (var c = 0; c < cols; c++) {
              if (block.isCovered(0, c)) continue;
              final tp = buildPainter(block.cells[0][c], width: spanW(0, c) - 2 * kCellPadding);
              hh = math.max(hh, tp.height + 2 * kCellPadding);
            }
            for (var c = 0; c < cols; c++) {
              if (block.isCovered(0, c)) continue;
              curCells.add(PlacedCell(Rect.fromLTWH(left + colX[c], y, spanW(0, c), hh), block.cells[0][c], 0, c, fill: block.fillAt(0, c)));
            }
            y += hh;
          }
        }
        for (var c = 0; c < cols; c++) {
          if (block.isCovered(r, c)) continue;
          curCells.add(PlacedCell(
              Rect.fromLTWH(left + colX[c], y, spanW(r, c), rowH), block.cells[r][c], r, c, fill: block.fillAt(r, c)));
        }
        y += rowH;
        atTop = false;
      }
      flush();
      y += 6;
    }
  }

  if (pages.length > 1 && pages.last.isEmpty) pages.removeLast();
  return LayoutResult(pages, s);
}
