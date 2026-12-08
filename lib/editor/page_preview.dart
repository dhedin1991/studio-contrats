import 'package:flutter/material.dart';

import '../engine/layout.dart';
import 'decor.dart';
import '../engine/model.dart';

/// Dessine une page à partir du résultat de mise en page (échelle 1 unité = 1 pt).
class PagePainter extends CustomPainter {
  PagePainter({
    required this.items,
    required this.setup,
    required this.pageIndex,
    required this.pageCount,
    required this.scale,
    this.decor,
  });

  final List<Placed> items;
  final PageSetup setup;
  final int pageIndex;
  final int pageCount;
  final double scale;
  final PageDecor? decor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final dc = decor;
    if (dc != null) paintElements(canvas, setup, dc, pageIndex, front: false);
    for (final it in items) {
      if (it is PlacedText) {
        final tp = buildPainter(it.runs,
            width: it.rect.width, align: it.align, lineHeight: it.lineHeight);
        tp.paint(canvas, it.rect.topLeft);
        if (it.marker != null && it.markerStyle != null) {
          final mp = TextPainter(
            text: TextSpan(
                text: it.marker,
                style: toTextStyle(it.markerStyle!, lineHeight: it.lineHeight)),
            textDirection: TextDirection.ltr,
          )..layout();
          mp.paint(canvas, Offset(it.rect.left - kListIndent + 2, it.rect.top));
        }
      } else if (it is PlacedTable) {
        final line = Paint()
          ..color = const Color(0xFF555555)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6;
        for (final c in it.cells) {
          if (it.borders) canvas.drawRect(c.rect, line);
          final tp = buildPainter(c.runs, width: c.rect.width - 2 * kCellPadding);
          tp.paint(canvas, c.rect.topLeft + const Offset(kCellPadding, kCellPadding));
        }
      }
    }
    if (dc != null) {
      paintElements(canvas, setup, dc, pageIndex, front: true);
      paintHeader(canvas, setup, dc, pageIndex);
      paintFooter(canvas, setup, dc, pageIndex);
    }
    if (setup.showPageNumbers) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'Page ${pageIndex + 1} / $pageCount',
          style: const TextStyle(
              fontFamily: kDefaultFont, fontSize: 9, color: Color(0xFF666666)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset((setup.pageWidth - tp.width) / 2,
            setup.pageHeight - setup.marginBottom / 2 - tp.height / 2),
      );
    }
    if (dc != null) paintSelection(canvas, setup, dc, pageIndex, scale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PagePainter old) => true;
}

class PagePreview extends StatelessWidget {
  const PagePreview({super.key, required this.layout, required this.zoom});

  final LayoutResult layout;

  /// 1.0 = page ajustée à la largeur disponible.
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final setup = layout.setup;
    return LayoutBuilder(builder: (context, box) {
      final avail = (box.maxWidth - 32).clamp(120.0, 5000.0);
      final scale = (avail / setup.pageWidth) * zoom;
      final pw = setup.pageWidth * scale;
      final ph = setup.pageHeight * scale;
      final contentW = pw + 32 > box.maxWidth ? pw + 32 : box.maxWidth;
      return Container(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF0A0E14)
            : const Color(0xFFE4E8EE),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: contentW,
            height: box.maxHeight,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 14),
              itemCount: layout.pages.length,
              itemBuilder: (_, i) => Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: RepaintBoundary(
                    child: Container(
                      width: pw,
                      height: ph,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 2)),
                        ],
                      ),
                      child: ClipRect(
                        child: CustomPaint(
                          painter: PagePainter(
                            items: layout.pages[i],
                            setup: setup,
                            pageIndex: i,
                            pageCount: layout.pageCount,
                            scale: scale,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
