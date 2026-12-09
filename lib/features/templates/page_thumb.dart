import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../editor/decor.dart';
import '../../editor/page_preview.dart';
import '../../engine/layout.dart';
import '../../engine/model.dart';

/// Miniature fidèle d'une page du document (même moteur que l'éditeur et l'export).
class PageThumb extends StatefulWidget {
  const PageThumb({super.key, required this.model, required this.width, this.page = 0, this.images = const {}});

  final DocModel model;
  final double width;
  final int page;
  final Map<String, ui.Image> images;

  @override
  State<PageThumb> createState() => _PageThumbState();
}

class _PageThumbState extends State<PageThumb> {
  String _json = '';
  LayoutResult? _layout;

  @override
  Widget build(BuildContext context) {
    final json = widget.model.toJsonString();
    if (json != _json || _layout == null) {
      _json = json;
      _layout = paginate(widget.model);
    }
    final layout = _layout!;
    final s = widget.model.setup;
    final page = widget.page.clamp(0, layout.pageCount - 1);
    final scale = widget.width / s.pageWidth;
    return Container(
      width: widget.width,
      height: s.pageHeight * scale,
      decoration: BoxDecoration(color: Colors.white, boxShadow: const [
        BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
      ]),
      child: CustomPaint(
        painter: PagePainter(
          items: layout.pages[page],
          setup: s,
          pageIndex: page,
          pageCount: layout.pageCount,
          scale: scale,
          decor: PageDecor.of(widget.model, widget.images),
        ),
      ),
    );
  }
}
