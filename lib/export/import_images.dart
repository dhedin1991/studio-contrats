import '../core/ids.dart';
import '../engine/elements.dart';
import '../engine/model.dart';
import '../features/assets/asset_import.dart';
import '../features/assets/asset_repository.dart';
import 'docx_import.dart';

/// Enregistre les images d'un fichier importé dans la bibliothèque et les place dans le
/// document comme éléments libres (déplaçables, redimensionnables, supprimables).
/// Retourne le nombre d'images reprises.
Future<int> attachImportedImages(AssetRepository repo, DocModel model, List<ImportedImage> images) async {
  var n = 0;
  final s = model.setup;
  for (final im in images) {
    try {
      final rec = await importImageBytes(repo, kind: 'image', name: im.name.isEmpty ? 'Image importée' : im.name, bytes: im.bytes);
      final full = !im.behind ? false : (im.w >= s.pageWidth * 0.9 && im.h >= s.pageHeight * 0.9);
      model.elements.add(DocElement(
        id: newId(),
        kind: ElementKind.image,
        assetId: rec.id,
        name: im.name,
        x: full ? 0 : im.x,
        y: full ? 0 : im.y,
        w: full ? s.pageWidth : im.w,
        h: full ? s.pageHeight : im.h,
        rotation: im.rotation,
        opacity: im.opacity,
        front: !im.behind,
        scope: im.page == null ? PageScope.all : PageScope.custom,
        pages: im.page == null ? null : [im.page!],
        fullPage: full,
      ));
      n++;
    } on FormatException {
      // format d'image non reconnu : ignoré
    }
  }
  return n;
}
