import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../editor/decor.dart';
import '../engine/model.dart';
import '../features/assets/asset_repository.dart';
import 'docx_export.dart';
import 'pdf_export.dart';

enum ExportFormat { pdf, docx }

extension ExportFormatInfo on ExportFormat {
  String get extension => this == ExportFormat.pdf ? 'pdf' : 'docx';
  String get label => this == ExportFormat.pdf ? 'PDF' : 'Word (.docx)';
}

/// Lit « 1-3, 5 », « 2 », « toutes » ou une saisie vide. Retourne les pages à partir de 0, ou null si la saisie est invalide.
Set<int>? parsePageRange(String input, int pageCount) {
  final s = input.trim().toLowerCase();
  if (s.isEmpty || s == 'toutes' || s == 'tout' || s == 'all') {
    return {for (var i = 0; i < pageCount; i++) i};
  }
  final out = <int>{};
  for (final part in s.split(RegExp(r'[,;\s]+'))) {
    if (part.isEmpty) continue;
    final m = RegExp(r'^(\d+)(?:\s*[-–—]\s*(\d+))?$').firstMatch(part);
    if (m == null) return null;
    final a = int.parse(m.group(1)!);
    final b = m.group(2) == null ? a : int.parse(m.group(2)!);
    if (a < 1 || b < a || b > pageCount) return null;
    for (var p = a; p <= b; p++) {
      out.add(p - 1);
    }
  }
  return out.isEmpty ? null : out;
}

/// Octets des images utilisées par le document (éléments et logo d'en-tête).
Future<Map<String, Uint8List>> loadExportAssets(AssetRepository repo, DocModel model) async {
  final out = <String, Uint8List>{};
  for (final id in PageDecor.assetIds(model)) {
    final b = await repo.loadBytes(id);
    if (b != null) out[id] = b;
  }
  return out;
}

Future<Uint8List> buildExport(ExportFormat f, DocModel model, Map<String, Uint8List> assets, {Set<int>? pages}) =>
    f == ExportFormat.pdf
        ? PdfExporter().build(model, assets, pages: pages)
        : DocxExporter().build(model, assets);

String safeFileName(String title, String ext) {
  final base = title.replaceAll(RegExp(r'[^\p{L}\p{N} ._-]', unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return '${base.isEmpty ? 'Document' : base}.$ext';
}

/// Demande l'emplacement et enregistre le fichier. Retourne le chemin choisi, ou null si annulé.
Future<String?> saveExportFile(Uint8List bytes, String fileName) async {
  final ext = fileName.split('.').last;
  final mobile = Platform.isAndroid || Platform.isIOS;
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Enregistrer le fichier',
    fileName: fileName,
    bytes: mobile ? bytes : null,
    type: FileType.custom,
    allowedExtensions: [ext],
  );
  if (path == null) return null;
  if (!mobile) {
    final p = path.toLowerCase().endsWith('.$ext') ? path : '$path.$ext';
    await File(p).writeAsBytes(bytes, flush: true);
    return p;
  }
  return path;
}
