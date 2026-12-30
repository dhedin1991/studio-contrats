import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/layout.dart';
import 'decor.dart';
import 'paper_theme.dart';
import 'doc_controller.dart';
import '../engine/elements.dart';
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
    this.darkPaper = false,
  });

  /// Papier sombre : affichage seulement, les couleurs réelles du document ne changent pas.
  final bool darkPaper;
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
    final dark = darkPaper;
    final map = dark ? paperColor : null;
    if (dc != null) paintDesign(canvas, setup, dc, dark: dark);
    if (dc != null) paintElements(canvas, setup, dc, pageIndex, front: false, dark: dark);
    for (final it in items) {
      if (it is PlacedText) {
        final tp = buildPainter(it.runs,
            width: it.rect.width, align: it.align, lineHeight: it.lineHeight, map: map);
        tp.paint(canvas, it.rect.topLeft);
        if (it.marker != null && it.markerStyle != null) {
          final mp = TextPainter(
            text: TextSpan(
                text: it.marker,
                style: toTextStyle(it.markerStyle!, lineHeight: it.lineHeight, map: map)),
            textDirection: TextDirection.ltr,
          )..layout();
          mp.paint(canvas, Offset(it.rect.left - kListIndent + 2, it.rect.top));
        }
      } else if (it is PlacedTable) {
        final line = Paint()
          ..color = dark ? paperColor(const Color(0xFF555555)) : const Color(0xFF555555)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6;
        for (final c in it.cells) {
          if (c.fill != null) canvas.drawRect(c.rect, Paint()..color = dark ? paperColor(Color(c.fill!)) : Color(c.fill!));
          if (it.borders) canvas.drawRect(c.rect, line);
          final tp = buildPainter(c.runs, width: c.rect.width - 2 * kCellPadding, map: map);
          tp.paint(canvas, c.rect.topLeft + const Offset(kCellPadding, kCellPadding));
        }
      }
    }
    if (dc != null) {
      paintElements(canvas, setup, dc, pageIndex, front: true, dark: dark);
      paintHeader(canvas, setup, dc, pageIndex, dark: dark);
      paintFooter(canvas, setup, dc, pageIndex, dark: dark);
    }
    paintPageNumber(canvas, setup, pageIndex, pageCount, dark: dark);
    if (dc != null) paintSelection(canvas, setup, dc, pageIndex, scale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PagePainter old) => true;
}

/// Aperçu A4 fidèle. Avec un [doc], les images, signatures et filigranes se sélectionnent
/// et se déplacent librement à la souris ou au doigt, comme dans Word ; la poignée en bas à
/// droite de l'élément sélectionné le redimensionne.
class PagePreview extends StatefulWidget {
  const PagePreview({
    super.key,
    required this.layout,
    required this.zoom,
    this.doc,
    this.images = const {},
    this.darkPaper = false,
  });

  /// Papier sombre (affichage seulement).
  final bool darkPaper;
  final LayoutResult layout;

  /// 1.0 = page ajustée à la largeur disponible.
  final double zoom;
  final DocController? doc;
  final Map<String, ui.Image> images;

  @override
  State<PagePreview> createState() => _PagePreviewState();
}

enum _DragMode { none, move, resize }

class _PagePreviewState extends State<PagePreview> {
  _DragMode _mode = _DragMode.none;
  String? _dragId;

  bool _onHandle(DocElement e, Offset p, double scale) {
    final c = e.rect.center;
    final a = e.rotation * math.pi / 180;
    final hx = e.w / 2, hy = e.h / 2;
    final corner = Offset(c.dx + hx * math.cos(a) - hy * math.sin(a),
        c.dy + hx * math.sin(a) + hy * math.cos(a));
    return (corner - p).distance <= 14 / scale;
  }

  void _down(PointerDownEvent ev, int pageIndex, double scale) {
    final doc = widget.doc;
    if (doc == null) return;
    final setup = widget.layout.setup;
    final p = ev.localPosition / scale;
    final sel = doc.selected;
    if (sel != null && sel.appliesTo(pageIndex) && !sel.locked && !sel.fullPage &&
        _onHandle(sel, p, scale)) {
      setState(() {
        _mode = _DragMode.resize;
        _dragId = sel.id;
      });
      return;
    }
    final els = doc.model.elements;
    final order = [...els.where((e) => e.front).toList().reversed, ...els.where((e) => !e.front).toList().reversed];
    DocElement? hit;
    for (final e in order) {
      if (e.fullPage || !e.appliesTo(pageIndex)) continue;
      if (e.hit(p.dx, p.dy, setup)) {
        hit = e;
        break;
      }
    }
    if (hit == null) {
      doc.select(null);
      return;
    }
    doc.select(hit.id);
    if (!hit.locked) {
      setState(() {
        _mode = _DragMode.move;
        _dragId = hit!.id;
      });
    }
  }

  void _move(PointerMoveEvent ev, double scale) {
    final doc = widget.doc;
    final id = _dragId;
    if (doc == null || id == null) return;
    final d = ev.delta / scale;
    if (_mode == _DragMode.move) {
      doc.moveElement(id, d.dx, d.dy);
    } else if (_mode == _DragMode.resize) {
      final e = doc.model.elements.where((e) => e.id == id).firstOrNull;
      if (e == null) return;
      final a = e.rotation * math.pi / 180;
      final along = d.dx * math.cos(a) + d.dy * math.sin(a);
      doc.resizeElementTo(id, e.w + along);
    }
  }

  void _up() {
    if (_mode != _DragMode.none) {
      setState(() {
        _mode = _DragMode.none;
        _dragId = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final setup = layout.setup;
    final doc = widget.doc;
    return LayoutBuilder(builder: (context, box) {
      final avail = (box.maxWidth - 32).clamp(120.0, 5000.0);
      final scale = (avail / setup.pageWidth) * widget.zoom;
      final pw = setup.pageWidth * scale;
      final ph = setup.pageHeight * scale;
      final contentW = pw + 32 > box.maxWidth ? pw + 32 : box.maxWidth;
      Widget page(int i) {
        Widget paint() => CustomPaint(
              painter: PagePainter(
                items: layout.pages[i],
                setup: setup,
                pageIndex: i,
                pageCount: layout.pageCount,
                scale: scale,
                darkPaper: widget.darkPaper,
                decor: doc == null
                    ? null
                    : PageDecor.of(doc.model, widget.images, selectedId: doc.selectedId),
              ),
            );
        return Listener(
          onPointerDown: (e) => _down(e, i, scale),
          onPointerMove: (e) => _move(e, scale),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: Container(
            width: pw,
            height: ph,
            decoration: BoxDecoration(
              color: paperBackground(dark: widget.darkPaper),
              boxShadow: [
                BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 2)),
              ],
            ),
            child: ClipRect(
              child: doc == null
                  ? paint()
                  : AnimatedBuilder(animation: doc, builder: (_, __) => paint()),
            ),
          ),
        );
      }

      return Container(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF0A0E14)
            : const Color(0xFFE4E8EE),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: _mode == _DragMode.none ? null : const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: contentW,
            height: box.maxHeight,
            child: ListView.builder(
              physics: _mode == _DragMode.none ? null : const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 14),
              itemCount: layout.pages.length,
              itemBuilder: (_, i) => Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: RepaintBoundary(child: page(i)),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
