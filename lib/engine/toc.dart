import 'layout.dart';
import 'model.dart';

/// Page de garde et table des matières.

const kTocTitle = 'Table des matières';

Paragraph _p(String text, {double size = 11, bool bold = false, int color = 0xFF000000, ParaAlign align = ParaAlign.left, double before = 0, double after = 6, ParaPreset preset = ParaPreset.normal}) =>
    Paragraph(
        runs: [TextRun(text, CharStyle(size: size, bold: bold, color: color))],
        align: align,
        spaceBefore: before,
        spaceAfter: after,
        preset: preset);

/// Blocs d'une page de garde : titre, sous-titre, organisation, date, puis saut de page.
List<Block> buildCoverPage({required String title, String subtitle = '', String organisation = '', String date = '', int accent = 0xFF1F3A6E}) => [
      _p('', after: 150),
      _p(title.toUpperCase(), size: 30, bold: true, color: accent, align: ParaAlign.center, after: 14),
      if (subtitle.isNotEmpty) _p(subtitle, size: 15, color: 0xFF444444, align: ParaAlign.center, after: 60),
      if (organisation.isNotEmpty) _p(organisation, size: 13, bold: true, align: ParaAlign.center, before: 120, after: 6),
      if (date.isNotEmpty) _p(date, size: 12, color: 0xFF444444, align: ParaAlign.center, after: 6),
      PageBreakBlock(),
    ];

bool _isHeading(Block b) => b is Paragraph && (b.preset == ParaPreset.heading1 || b.preset == ParaPreset.heading2) && b.text.trim().isNotEmpty;

/// Index du paragraphe « Table des matières » suivi de son tableau, ou -1.
int tocIndex(DocModel m) {
  for (var i = 0; i < m.blocks.length - 1; i++) {
    final b = m.blocks[i];
    if (b is Paragraph && b.text.trim() == kTocTitle && m.blocks[i + 1] is TableBlock) return i;
  }
  return -1;
}

TableBlock _tableFor(DocModel m, Map<String, int> pages) {
  final heads = [for (final b in m.blocks) if (_isHeading(b)) b as Paragraph];
  final rows = heads.isEmpty ? 1 : heads.length;
  final t = TableBlock.empty(rows, 2)
    ..borders = false
    ..weights = [0.9, 0.1];
  if (heads.isEmpty) {
    t.cells[0][0] = [const TextRun('Aucun titre trouvé : utilisez le style « Titre 1 » ou « Titre 2 ».', TableBlock.cellStyle)];
    t.cells[0][1] = [const TextRun('', TableBlock.cellStyle)];
  }
  for (var i = 0; i < heads.length; i++) {
    final h = heads[i];
    final sub = h.preset == ParaPreset.heading2;
    t.cells[i][0] = [TextRun('${sub ? '    ' : ''}${h.text.trim()}', CharStyle(size: 10.5, bold: !sub))];
    t.cells[i][1] = [TextRun('${pages[h.id] ?? ''}', const CharStyle(size: 10.5))];
  }
  return t;
}

Map<String, int> _pageOfHeadings(DocModel m) {
  final layout = paginate(m);
  final out = <String, int>{};
  for (var p = 0; p < layout.pages.length; p++) {
    for (final it in layout.pages[p]) {
      if (it is PlacedText && !out.containsKey(it.blockId)) out[it.blockId] = p + 1;
    }
  }
  return out;
}

/// Crée la table des matières à la position [at] (ou la met à jour si elle existe). Retourne son index.
int insertOrUpdateToc(DocModel m, {int? at}) {
  var idx = tocIndex(m);
  if (idx < 0) {
    idx = (at ?? 0).clamp(0, m.blocks.length);
    m.blocks.insertAll(idx, [_p(kTocTitle, size: 16, bold: true, color: 0xFF1F3A6E, after: 10, preset: ParaPreset.normal), _tableFor(m, const {})]);
  }
  // deux passages : la table elle-même peut décaler les pages
  for (var pass = 0; pass < 2; pass++) {
    final fresh = _tableFor(m, _pageOfHeadings(m));
    final old = m.blocks[idx + 1] as TableBlock;
    m.blocks[idx + 1] = TableBlock(id: old.id, cells: fresh.cells, borders: false, weights: [0.9, 0.1]);
  }
  return idx;
}
