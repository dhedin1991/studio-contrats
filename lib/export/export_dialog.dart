import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import 'package:pdf/pdf.dart' show PdfPageFormat;

import '../core/providers.dart';
import '../editor/decor.dart';
import '../editor/doc_controller.dart';
import '../engine/layout.dart';
import '../engine/model.dart';
import '../engine/legal_check.dart';
import '../engine/quality.dart';
import '../features/templates/page_thumb.dart';
import 'export_service.dart';

/// Exportation : contrôle qualité, format, pages, orientation, aperçu, enregistrement.
Future<void> showExportDialog(BuildContext context, DocController doc, String title) => showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(child: ExportDialog(doc: doc, title: title)),
    );

class ExportDialog extends ConsumerStatefulWidget {
  const ExportDialog({super.key, required this.doc, required this.title});

  final DocController doc;
  final String title;

  @override
  ConsumerState<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends ConsumerState<ExportDialog> {
  ExportFormat _format = ExportFormat.pdf;
  late bool _landscape = widget.doc.model.setup.landscape;
  final _range = TextEditingController();
  late DocModel _model;
  late LayoutResult _layout;
  List<QcIssue> _issues = const [];
  final Map<String, ui.Image> _images = {};
  Map<String, Uint8List> _assets = {};
  bool _busy = false;
  String? _message;
  bool _qcOpen = true;

  @override
  void initState() {
    super.initState();
    _range.addListener(() => setState(() {}));
    _prepare();
  }

  @override
  void dispose() {
    final c = _range;
    Future.delayed(const Duration(milliseconds: 500), c.dispose);
    super.dispose();
  }

  DocModel _copy() {
    final m = DocModel.fromJsonString(widget.doc.snapshot().toJsonString());
    m.setup.landscape = _landscape;
    return m;
  }

  Future<void> _prepare() async {
    final repo = ref.read(assetRepositoryProvider);
    _model = _copy();
    _layout = paginate(_model);
    final assets = await loadExportAssets(repo, _model);
    final images = <String, ui.Image>{};
    for (final id in PageDecor.assetIds(_model)) {
      final img = await ref.read(assetImageProvider(id).future);
      if (img != null) images[id] = img;
    }
    final sigs = {for (final a in await repo.list(kind: 'signature')) a.id};
    final stamps = {for (final a in await repo.list(kind: 'stamp')) a.id};
    if (!mounted) return;
    setState(() {
      _assets = assets;
      _images
        ..clear()
        ..addAll(images);
      _issues = [
        ...checkQuality(_model, _layout, signatureIds: sigs, stampIds: stamps),
        ...checkConsistency(_model, hasSignature: _model.elements.any((e) => e.assetId != null && sigs.contains(e.assetId))),
      ];
    });
  }

  void _setOrientation(bool landscape) {
    setState(() {
      _landscape = landscape;
      _model = _copy();
      _layout = paginate(_model);
    });
    _prepare();
  }

  Future<Uint8List> _bytes() async {
    final pages = parsePageRange(_range.text, _layout.pageCount);
    return buildExport(_format, _model, _assets, pages: _format == ExportFormat.pdf ? pages : null);
  }

  Future<void> _save() async {
    final pages = parsePageRange(_range.text, _layout.pageCount);
    if (pages == null) {
      setState(() => _message = 'Pages invalides. Exemples : 1-3, 5 — ou laissez vide pour toutes les pages.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final bytes = await _bytes();
      final path = await saveExportFile(bytes, safeFileName(widget.title, _format.extension));
      if (mounted) {
        setState(() => _message = path == null ? 'Enregistrement annulé.' : 'Fichier enregistré : $path');
      }
    } catch (e) {
      if (mounted) setState(() => _message = 'Échec de l’exportation : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Impression : ouvre la fenêtre d'impression du système (imprimante, copies, format, aperçu).
  Future<void> _print() async {
    final pages = parsePageRange(_range.text, _layout.pageCount);
    if (pages == null) {
      setState(() => _message = 'Pages invalides. Exemples : 1-3, 5 — ou laissez vide pour toutes les pages.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final pdf = await buildExport(ExportFormat.pdf, _model, _assets, pages: pages);
      await Printing.layoutPdf(
        name: safeFileName(widget.title, 'pdf'),
        format: _model.setup.landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        onLayout: (_) async => pdf,
      );
    } catch (e) {
      if (mounted) setState(() => _message = 'Impression impossible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _qc(ColorScheme scheme) {
    final warns = _issues.where((i) => i.level == QcLevel.warning).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListTile(
          leading: Icon(warns == 0 ? Icons.verified_outlined : Icons.warning_amber_rounded,
              color: warns == 0 ? Colors.green : Colors.orange),
          title: Text(_issues.isEmpty
              ? 'Contrôle qualité : aucun problème détecté'
              : 'Contrôle qualité : $warns avertissement${warns > 1 ? 's' : ''}, ${_issues.length - warns} remarque${_issues.length - warns > 1 ? 's' : ''}'),
          subtitle: const Text('Le document n’est jamais modifié automatiquement.'),
          trailing: _issues.isEmpty ? null : Icon(_qcOpen ? Icons.expand_less : Icons.expand_more),
          onTap: _issues.isEmpty ? null : () => setState(() => _qcOpen = !_qcOpen),
        ),
        if (_qcOpen)
          for (final i in _issues)
            ListTile(
              dense: true,
              leading: Icon(i.level == QcLevel.warning ? Icons.error_outline : Icons.info_outline,
                  size: 20, color: i.level == QcLevel.warning ? Colors.orange : scheme.primary),
              title: Text(i.page == null ? i.title : '${i.title} (page ${i.page})'),
              subtitle: Text(i.detail),
            ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pages = parsePageRange(_range.text, _layout.pageCount);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exporter le document'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
        actions: [
          TextButton.icon(
              onPressed: _busy ? null : _print, icon: const Icon(Icons.print_outlined, size: 18), label: const Text('Imprimer')),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_alt, size: 18),
              label: Text('Enregistrer en ${_format.extension.toUpperCase()}'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _qc(scheme),
          const SizedBox(height: 16),
          Wrap(spacing: 24, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Format', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              SegmentedButton<ExportFormat>(
                segments: [for (final f in ExportFormat.values) ButtonSegment(value: f, label: Text(f.label))],
                selected: {_format},
                onSelectionChanged: (v) => setState(() => _format = v.first),
              ),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Orientation (A4)', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Portrait'), icon: Icon(Icons.crop_portrait, size: 16)),
                  ButtonSegment(value: true, label: Text('Paysage'), icon: Icon(Icons.crop_landscape, size: 16)),
                ],
                selected: {_landscape},
                onSelectionChanged: (v) => _setOrientation(v.first),
              ),
            ]),
            SizedBox(
              width: 240,
              child: TextField(
                controller: _range,
                decoration: InputDecoration(
                  labelText: 'Pages à exporter',
                  hintText: 'Toutes (ou 1-3, 5)',
                  helperText: _format == ExportFormat.docx ? 'Word : toutes les pages' : '${_layout.pageCount} page(s) au total',
                  errorText: pages == null ? 'Saisie invalide' : null,
                  isDense: true,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          const Text('Aperçu avant exportation', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SizedBox(
            height: 330,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _layout.pageCount,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, i) {
                final included = _format == ExportFormat.docx || pages == null || pages.contains(i);
                final w = _landscape ? 300.0 : 220.0;
                return Opacity(
                  opacity: included ? 1 : 0.3,
                  child: Column(children: [
                    PageThumb(model: _model, width: w, page: i, images: _images),
                    const SizedBox(height: 6),
                    Text('Page ${i + 1}', style: const TextStyle(fontSize: 12)),
                  ]),
                );
              },
            ),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(_message!, style: TextStyle(color: scheme.primary)),
            ),
          const SizedBox(height: 12),
          Text(
            'Le PDF reproduit l’aperçu à l’identique. Le fichier Word reste modifiable ; ses cadres et bandeaux de design sont approchés.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
