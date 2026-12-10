import 'dart:math' as math;
import 'dart:ui';

import 'elements.dart';
import 'layout.dart';
import 'model.dart';

enum QcLevel { warning, info }

/// Un point relevé par le contrôle qualité. Le contrôle ne modifie jamais le document.
class QcIssue {
  const QcIssue(this.level, this.title, this.detail, {this.page});

  final QcLevel level;
  final String title;
  final String detail;

  /// Numéro de page (à partir de 1), si le point concerne une page précise.
  final int? page;
}

Rect _bounds(DocElement e) {
  final r = e.rotation * math.pi / 180;
  final c = math.cos(r).abs(), s = math.sin(r).abs();
  final w = e.w * c + e.h * s, h = e.w * s + e.h * c;
  final cx = e.x + e.w / 2, cy = e.y + e.h / 2;
  return Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);
}

/// Vérifie le document avant exportation.
/// [signatureIds] et [stampIds] : identifiants des dessins qui sont des signatures ou des cachets.
List<QcIssue> checkQuality(DocModel model, LayoutResult layout,
    {Set<String> signatureIds = const {}, Set<String> stampIds = const {}}) {
  final out = <QcIssue>[];
  final s = layout.setup;
  final pageRect = Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight);

  // Champs non renseignés
  final empty = [for (final k in model.fieldKeys) if ((model.fields[k] ?? '').trim().isEmpty) k];
  if (empty.isNotEmpty) {
    final shown = empty.take(8).map((k) => '{{$k}}').join(', ');
    out.add(QcIssue(QcLevel.warning, 'Informations manquantes',
        '${empty.length} champ(s) automatique(s) ne sont pas remplis et apparaîtront tels quels : $shown${empty.length > 8 ? '…' : ''}. Ouvrez Outils ▸ Champs automatiques.'));
  }

  // Pages vides, dernière page presque vide
  for (var i = 0; i < layout.pages.length; i++) {
    final items = layout.pages[i];
    if (items.isEmpty) {
      out.add(QcIssue(QcLevel.warning, 'Page vide', 'La page ${i + 1} ne contient aucun texte ni tableau.', page: i + 1));
    }
  }
  if (layout.pageCount > 1 && layout.pages.last.isNotEmpty) {
    final last = layout.pages.last;
    final top = last.map((p) => p.rect.top).reduce(math.min);
    final bottom = last.map((p) => p.rect.bottom).reduce(math.max);
    if (bottom - top < s.contentHeight * 0.08) {
      out.add(QcIssue(QcLevel.info, 'Dernière page presque vide',
          'La page ${layout.pageCount} ne contient que quelques lignes. Réduisez un espacement ou une marge pour la faire tenir sur la page précédente si vous le souhaitez.',
          page: layout.pageCount));
    }
  }

  // Éléments graphiques
  final list = model.elements;
  for (final e in list) {
    if (e.fullPage) continue;
    final b = _bounds(e);
    final pages = [
      for (var i = 0; i < layout.pageCount; i++)
        if (e.appliesTo(i)) i
    ];
    final label = e.name.isNotEmpty ? e.name : (e.kind == ElementKind.watermark ? 'Filigrane' : 'Image');
    if (e.kind == ElementKind.image && e.assetId == null) {
      out.add(QcIssue(QcLevel.warning, 'Image manquante', '« $label » n’a plus de fichier associé.'));
    }
    final inter = b.intersect(pageRect);
    final visible = inter.width <= 0 || inter.height <= 0 ? 0.0 : inter.width * inter.height;
    final area = math.max(1.0, b.width * b.height);
    if (e.kind == ElementKind.image && visible / area < 0.98) {
      out.add(QcIssue(
          visible / area < 0.2 ? QcLevel.warning : QcLevel.info,
          'Image qui dépasse de la page',
          '« $label » dépasse du bord de la page${visible / area < 0.2 ? ' et est presque invisible' : ''}.',
          page: pages.isEmpty ? null : pages.first + 1));
    }
    final isSig = e.assetId != null && signatureIds.contains(e.assetId);
    final isStamp = e.assetId != null && stampIds.contains(e.assetId);
    if (isSig || isStamp) {
      final cy = b.center.dy / s.pageHeight;
      if (cy < 0.2) {
        out.add(QcIssue(QcLevel.warning, isSig ? 'Signature mal placée' : 'Cachet mal placé',
            '« $label » est tout en haut de la page. Les signatures et cachets se placent d’ordinaire en bas, près de la mention « Fait à… ».',
            page: pages.isEmpty ? null : pages.first + 1));
      }
      if (b.left < s.marginLeft * 0.3 || b.right > s.pageWidth - s.marginRight * 0.3) {
        out.add(QcIssue(QcLevel.warning, 'Élément trop près du bord',
            '« $label » touche le bord de la page et risque d’être coupé à l’impression.',
            page: pages.isEmpty ? null : pages.first + 1));
      }
    }
  }

  // Chevauchements entre éléments de premier plan (hors fonds et filigranes)
  final fg = [
    for (final e in list)
      if (e.kind == ElementKind.image && !e.fullPage && e.front) e
  ];
  for (var i = 0; i < fg.length; i++) {
    for (var j = i + 1; j < fg.length; j++) {
      final a = fg[i], b = fg[j];
      final shared = [
        for (var p = 0; p < layout.pageCount; p++)
          if (a.appliesTo(p) && b.appliesTo(p)) p
      ];
      if (shared.isEmpty) continue;
      final ra = _bounds(a), rb = _bounds(b);
      final inter = ra.intersect(rb);
      if (inter.width <= 0 || inter.height <= 0) continue;
      final ratio = inter.width * inter.height / math.min(ra.width * ra.height, rb.width * rb.height);
      final isMix = (stampIds.contains(a.assetId) && signatureIds.contains(b.assetId)) ||
          (stampIds.contains(b.assetId) && signatureIds.contains(a.assetId));
      if (ratio > 0.3 && !(isMix && ratio < 0.6)) {
        out.add(QcIssue(QcLevel.warning, 'Éléments qui se chevauchent',
            '« ${a.name.isEmpty ? 'Image' : a.name} » et « ${b.name.isEmpty ? 'Image' : b.name} » se recouvrent sur ${(ratio * 100).round()} % de la plus petite.',
            page: shared.first + 1));
      }
    }
  }

  // En-tête et pied de page vides
  if (model.header.enabled && !model.header.hasContent) {
    out.add(const QcIssue(QcLevel.info, 'En-tête vide', 'L’en-tête est activé mais ne contient ni texte ni logo.'));
  }
  if (model.footer.enabled && model.footer.lines.isEmpty && model.footer.text.trim().isEmpty) {
    out.add(const QcIssue(QcLevel.info, 'Pied de page vide', 'Le pied de page est activé mais ne contient aucun texte.'));
  }

  // Titre isolé en bas de page, ou texte dépassant dans la marge
  for (var i = 0; i < layout.pages.length; i++) {
    for (final p in layout.pages[i]) {
      if (p.rect.bottom > s.pageHeight - 8 || p.rect.right > s.pageWidth - 4) {
        out.add(QcIssue(QcLevel.warning, 'Texte coupé', 'Du texte touche le bord de la page ${i + 1}.', page: i + 1));
        break;
      }
    }
  }
  return out;
}
