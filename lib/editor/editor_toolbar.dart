import 'package:flutter/material.dart';

import '../engine/billing.dart';
import '../engine/elements.dart';
import '../engine/schedule.dart';
import '../engine/text_case.dart';
import '../engine/model.dart';
import '../features/assets/asset_picker.dart';
import '../features/signatures/signature_insert.dart';
import 'doc_controller.dart';

/// Couleurs de surlignage proposées (0 = aucun).
const _highlights = <(String, int)>[
  ('Jaune', 0xFFFFF176),
  ('Vert', 0xFFA5D6A7),
  ('Bleu clair', 0xFF90CAF9),
  ('Rose', 0xFFF48FB1),
  ('Orange', 0xFFFFCC80),
  ('Gris', 0xFFE0E0E0),
  ('Aucun surlignage', 0),
];

/// Symboles courants des contrats et courriers.
const kSymbols = <(String, String)>[
  ('€', 'euro'), ('£', 'livre'), ('§', 'paragraphe'), ('©', 'copyright'), ('®', 'marque déposée'), ('™', 'marque'),
  ('°', 'degré'), ('n°', 'numéro'), ('²', 'au carré'), ('³', 'au cube'), ('½', 'un demi'), ('¼', 'un quart'),
  ('«\u00A0\u00A0»', 'guillemets'), ('–', 'tiret demi-cadratin'), ('—', 'tiret cadratin'), ('…', 'points de suspension'),
  ('•', 'puce'), ('✓', 'coche'), ('☐', 'case à cocher'), ('→', 'flèche'), ('±', 'plus ou moins'), ('≥', 'supérieur ou égal'),
];

const _palette = <int>[
  0xFF000000,
  0xFF444444,
  0xFF1F3A6E,
  0xFF1F5FD6,
  0xFFC0392B,
  0xFF1E8449,
  0xFFD68910,
  0xFF7D3C98,
  0xFFA8842C,
  0xFF808080,
];

const _mmPerPt = 25.4 / 72;

String _sizeLabel(double s) => s == s.roundToDouble() ? s.toInt().toString() : s.toString();

class EditorToolbar extends StatelessWidget {
  const EditorToolbar({super.key, required this.doc, this.onOpenLayers, this.onPasteImage});

  /// Colle l'image du presse-papiers.
  final VoidCallback? onPasteImage;

  final DocController doc;

  /// Ouvre le panneau Calques (fonds, filigranes, en-tête, réglages fins).
  final VoidCallback? onOpenLayers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerHighest,
      height: 46,
      // Les boutons ne doivent pas voler le focus au champ de texte.
      child: ExcludeFocus(
        child: AnimatedBuilder(
          animation: doc,
          builder: (context, _) {
            final st = doc.currentStyle;
            final p = doc.activeParagraph;
            return ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              children: [
                IconButton(
                  key: const ValueKey('btn-undo'),
                  tooltip: 'Annuler (Ctrl+Z)',
                  visualDensity: VisualDensity.compact,
                  onPressed: doc.canUndo ? doc.undo : null,
                  icon: const Icon(Icons.undo, size: 20),
                ),
                IconButton(
                  key: const ValueKey('btn-redo'),
                  tooltip: 'Rétablir (Ctrl+Y)',
                  visualDensity: VisualDensity.compact,
                  onPressed: doc.canRedo ? doc.redo : null,
                  icon: const Icon(Icons.redo, size: 20),
                ),
                _sep(),
                _menu<ParaPreset>(
                  context,
                  label: p?.preset.label ?? 'Style',
                  width: 108,
                  tooltip: 'Style de paragraphe',
                  items: {for (final v in ParaPreset.values) v: v.label},
                  onSelected: doc.setPreset,
                ),
                _fontMenu(context, st.font),
                _menu<double>(
                  context,
                  label: _sizeLabel(st.size),
                  width: 52,
                  tooltip: 'Taille',
                  items: {for (final s in kFontSizes) s: _sizeLabel(s)},
                  onSelected: (v) => doc.applyCharStyle((s) => s.copyWith(size: v)),
                ),
                _sep(),
                _btn(context, Icons.format_bold, 'Gras', st.bold,
                    () => doc.applyCharStyle((s) => s.copyWith(bold: !st.bold))),
                _btn(context, Icons.format_italic, 'Italique', st.italic,
                    () => doc.applyCharStyle((s) => s.copyWith(italic: !st.italic))),
                _btn(context, Icons.format_underlined, 'Souligné', st.underline,
                    () => doc.applyCharStyle((s) => s.copyWith(underline: !st.underline))),
                _btn(context, Icons.strikethrough_s, 'Barré', st.strike,
                    () => doc.applyCharStyle((s) => s.copyWith(strike: !st.strike))),
                PopupMenuButton<int>(
                  key: const ValueKey('highlight-menu'),
                  tooltip: 'Surligner',
                  icon: Icon(Icons.border_color, size: 20, color: st.highlight != 0 ? Color(st.highlight) : null),
                  onSelected: (c) => doc.applyCharStyle((s) => s.copyWith(highlight: c)),
                  itemBuilder: (_) => [
                    for (final e in _highlights)
                      PopupMenuItem(
                        value: e.$2,
                        height: 36,
                        child: Row(children: [
                          Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                  color: e.$2 == 0 ? null : Color(e.$2), shape: BoxShape.circle, border: Border.all(color: Colors.black26)),
                              child: e.$2 == 0 ? const Icon(Icons.close, size: 12) : null),
                          const SizedBox(width: 8),
                          Text(e.$1),
                        ]),
                      ),
                  ],
                ),
                _btn(context, Icons.link, 'Lien (adresse web ou e-mail)', st.link != null, () => _linkDialog(context)),
                _btn(context, Icons.format_paint_outlined, doc.formatPainterArmed ? 'Reproduire la mise en forme : sélectionnez le texte à modifier puis cliquez de nouveau' : 'Reproduire la mise en forme', doc.formatPainterArmed,
                    () => doc.useFormatPainter()),
                PopupMenuButton<CaseMode>(
                  key: const ValueKey('case-menu'),
                  tooltip: 'Modifier la casse',
                  icon: const Icon(Icons.text_format, size: 20),
                  onSelected: (m) => doc.changeSelectionCase(m),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: CaseMode.sentence, child: Text('Première lettre de la phrase en majuscule')),
                    PopupMenuItem(value: CaseMode.lower, child: Text('minuscules')),
                    PopupMenuItem(value: CaseMode.upper, child: Text('MAJUSCULES')),
                    PopupMenuItem(value: CaseMode.title, child: Text('Majuscule À Chaque Mot')),
                  ],
                ),
                _btn(context, Icons.format_clear, 'Effacer la mise en forme', false,
                    () => doc.applyCharStyle((s) => CharStyle(font: s.font))),
                PopupMenuButton<String>(
                  key: const ValueKey('symbol-menu'),
                  tooltip: 'Symbole ou date',
                  icon: const Icon(Icons.emoji_symbols, size: 20),
                  onSelected: (v) {
                    if (v == '@date') {
                      final d = DateTime.now();
                      doc.insertAtCursor('${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}');
                    } else {
                      doc.insertAtCursor(v);
                    }
                    doc.refocus();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: '@date', child: Text('Date du jour')),
                    const PopupMenuDivider(),
                    for (final s in kSymbols) PopupMenuItem(value: s.$1, height: 34, child: Text('${s.$1}   ${s.$2}')),
                  ],
                ),
                PopupMenuButton<int>(
                  tooltip: 'Couleur du texte',
                  icon: Icon(Icons.format_color_text, size: 20, color: Color(st.color)),
                  onSelected: (c) => doc.applyCharStyle((s) => s.copyWith(color: c)),
                  itemBuilder: (_) => [
                    for (final c in _palette)
                      PopupMenuItem(
                        value: c,
                        height: 36,
                        child: Row(children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.black26)),
                          ),
                        ]),
                      ),
                  ],
                ),
                _sep(),
                _btn(context, Icons.format_align_left, 'Aligner à gauche',
                    p?.align == ParaAlign.left, () => doc.setAlign(ParaAlign.left)),
                _btn(context, Icons.format_align_center, 'Centrer',
                    p?.align == ParaAlign.center, () => doc.setAlign(ParaAlign.center)),
                _btn(context, Icons.format_align_right, 'Aligner à droite',
                    p?.align == ParaAlign.right, () => doc.setAlign(ParaAlign.right)),
                _btn(context, Icons.format_align_justify, 'Justifier',
                    p?.align == ParaAlign.justify, () => doc.setAlign(ParaAlign.justify)),
                _sep(),
                _btn(context, Icons.format_list_bulleted, 'Liste à puces',
                    p?.list == ListKind.bullet, () => doc.toggleList(ListKind.bullet)),
                _btn(context, Icons.format_list_numbered, 'Liste numérotée',
                    p?.list == ListKind.numbered, () => doc.toggleList(ListKind.numbered)),
                _btn(context, Icons.format_indent_decrease, 'Réduire le retrait', false,
                    () => doc.changeIndent(-18)),
                _btn(context, Icons.format_indent_increase, 'Augmenter le retrait', false,
                    () => doc.changeIndent(18)),
                PopupMenuButton<String>(
                  tooltip: 'Interligne et espacement',
                  icon: const Icon(Icons.format_line_spacing, size: 20),
                  onSelected: (v) {
                    final parts = v.split(':');
                    final n = double.parse(parts[1]);
                    switch (parts[0]) {
                      case 'lh':
                        doc.setLineHeight(n);
                      case 'sb':
                        doc.setSpaceBefore(n);
                      case 'sa':
                        doc.setSpaceAfter(n);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(enabled: false, height: 28, child: Text('Interligne')),
                    PopupMenuItem(value: 'lh:1.0', child: Text('Simple')),
                    PopupMenuItem(value: 'lh:1.15', child: Text('1,15')),
                    PopupMenuItem(value: 'lh:1.5', child: Text('1,5')),
                    PopupMenuItem(value: 'lh:2.0', child: Text('Double')),
                    PopupMenuDivider(),
                    PopupMenuItem(enabled: false, height: 28, child: Text('Espace après')),
                    PopupMenuItem(value: 'sa:0', child: Text('0 pt')),
                    PopupMenuItem(value: 'sa:6', child: Text('6 pt')),
                    PopupMenuItem(value: 'sa:12', child: Text('12 pt')),
                    PopupMenuItem(value: 'sa:18', child: Text('18 pt')),
                    PopupMenuDivider(),
                    PopupMenuItem(enabled: false, height: 28, child: Text('Espace avant')),
                    PopupMenuItem(value: 'sb:0', child: Text('0 pt')),
                    PopupMenuItem(value: 'sb:6', child: Text('6 pt')),
                    PopupMenuItem(value: 'sb:12', child: Text('12 pt')),
                    PopupMenuItem(value: 'sb:18', child: Text('18 pt')),
                  ],
                ),
                _sep(),
                PopupMenuButton<String>(
                  tooltip: 'Insérer',
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  onSelected: (v) => _insert(context, v),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'image', child: ListTile(dense: true, leading: Icon(Icons.image_outlined), title: Text('Image…'))),
                    if (onPasteImage != null)
                      const PopupMenuItem(value: 'paste', child: ListTile(dense: true, leading: Icon(Icons.content_paste_go_outlined), title: Text('Image du presse-papiers  (Ctrl+Maj+V)'))),
                    const PopupMenuItem(value: 'logo', child: ListTile(dense: true, leading: Icon(Icons.badge_outlined), title: Text('Logo…'))),
                    const PopupMenuItem(value: 'stamp', child: ListTile(dense: true, leading: Icon(Icons.approval_outlined), title: Text('Cachet…'))),
                    const PopupMenuItem(value: 'signature', child: ListTile(dense: true, leading: Icon(Icons.draw_outlined), title: Text('Signature…'))),
                    if (onOpenLayers != null)
                      PopupMenuItem(value: 'layers', child: ListTile(dense: true, leading: Icon(Icons.layers_outlined), title: Text('Fonds, filigranes, en-tête…'))),
                    const PopupMenuItem(value: 'cover', child: ListTile(dense: true, leading: Icon(Icons.article_outlined), title: Text('Page de garde…'))),
                    const PopupMenuItem(value: 'schedule', child: ListTile(dense: true, leading: Icon(Icons.calendar_view_month_outlined), title: Text('Tableau de remboursement…'))),
                    PopupMenuItem(value: 'toc', child: ListTile(dense: true, leading: const Icon(Icons.format_list_numbered), title: Text(doc.hasToc ? 'Mettre à jour la table des matières' : 'Table des matières'))),
                    PopupMenuItem(value: 'draft', child: ListTile(dense: true, leading: const Icon(Icons.edit_note_outlined), title: Text(doc.hasDraftWatermark ? 'Retirer le filigrane BROUILLON' : 'Filigrane BROUILLON'))),
                    const PopupMenuDivider(),
                    const PopupMenuItem(value: 'columns', child: Text('Colonnes de texte…')),
                    const PopupMenuItem(value: 'pagebreak', child: Text('Saut de page')),
                    const PopupMenuItem(value: 'table', child: Text('Tableau…')),
                    if (doc.activeTable != null) ...const [
                      PopupMenuDivider(),
                      PopupMenuItem(value: 'rowBefore', child: Text('Tableau : insérer une ligne au-dessus')),
                      PopupMenuItem(value: 'rowAfter', child: Text('Tableau : ajouter une ligne en dessous')),
                      PopupMenuItem(value: 'colBefore', child: Text('Tableau : insérer une colonne à gauche')),
                      PopupMenuItem(value: 'colAfter', child: Text('Tableau : ajouter une colonne à droite')),
                      PopupMenuItem(value: 'mergeRight', child: Text('Tableau : fusionner avec la cellule de droite')),
                      PopupMenuItem(value: 'unmerge', child: Text('Tableau : scinder la cellule fusionnée')),
                      PopupMenuItem(value: 'widthsDialog', child: Text('Tableau : largeur des colonnes…')),
                      PopupMenuItem(value: 'delRow', child: Text('Tableau : supprimer la ligne')),
                      PopupMenuItem(value: 'delCol', child: Text('Tableau : supprimer la colonne')),
                      PopupMenuItem(value: 'headerRow', child: Text('Tableau : première ligne en en-tête (répétée)')),
                      PopupMenuItem(value: 'fillDialog', child: Text('Tableau : couleur de fond…')),
                      PopupMenuItem(value: 'borders', child: Text('Tableau : afficher / masquer les bordures')),
                      PopupMenuItem(value: 'delTable', child: Text('Tableau : supprimer')),
                    ],
                  ],
                ),
                _btn(context, Icons.tune, 'Mise en page (marges, orientation)', false,
                    () => _pageSetup(context)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sep() => const SizedBox(
      width: 14, child: Center(child: SizedBox(height: 22, child: VerticalDivider(width: 1))));

  Widget _btn(BuildContext context, IconData icon, String tip, bool selected,
      VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: selected ? scheme.primary : null),
      style: IconButton.styleFrom(
        backgroundColor: selected ? scheme.primary.withAlpha(36) : null,
      ),
    );
  }

  /// Menu des polices : regroupé par usage, chaque nom écrit dans sa propre police.
  Widget _fontMenu(BuildContext context, String current) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Police',
      onSelected: (f) => doc.applyCharStyle((s) => s.copyWith(font: f)),
      itemBuilder: (_) => [
        for (final g in kFontGroups.entries) ...[
          PopupMenuItem<String>(
            enabled: false,
            height: 28,
            child: Text(g.key.toUpperCase(),
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: scheme.primary)),
          ),
          for (final k in g.value)
            PopupMenuItem<String>(
              value: k,
              height: 38,
              child: Row(children: [
                Icon(Icons.check, size: 16, color: k == current ? scheme.primary : Colors.transparent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text((kFonts[k] ?? k).split(' (').first, style: TextStyle(fontFamily: k, fontSize: 16), overflow: TextOverflow.ellipsis),
                ),
                Text(((kFonts[k] ?? '').contains('(') ? (kFonts[k]!).split(' (').last.replaceAll(')', '') : ''),
                    style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
              ]),
            ),
        ],
      ],
      child: Container(
        width: 140,
        height: 32,
        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
        padding: const EdgeInsets.only(left: 8, right: 2),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(children: [
          Expanded(
            child: Text((kFonts[current] ?? current).split(' (').first,
                overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontFamily: kFonts.containsKey(current) ? current : null)),
          ),
          const Icon(Icons.arrow_drop_down, size: 18),
        ]),
      ),
    );
  }

  Widget _menu<T>(
    BuildContext context, {
    required String label,
    required double width,
    required String tooltip,
    required Map<T, String> items,
    required void Function(T) onSelected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final e in items.entries) PopupMenuItem<T>(value: e.key, child: Text(e.value)),
      ],
      child: Container(
        width: width,
        height: 32,
        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
        padding: const EdgeInsets.only(left: 8, right: 2),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
            ),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }

  Future<void> _scheduleDialog(BuildContext context) async {
    final amount = TextEditingController(text: doc.model.fields['montant'] ?? '');
    final rate = TextEditingController(text: '5');
    final months = TextEditingController(text: '12');
    final now = DateTime.now();
    var first = DateTime(now.year, now.month + 1, now.day);
    var mode = RepaymentMode.constantPayment;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Tableau de remboursement'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: amount, decoration: const InputDecoration(labelText: 'Montant emprunté', hintText: 'Ex. : 10 000 €', prefixIcon: Icon(Icons.payments_outlined))),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: rate, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Taux annuel (%)', prefixIcon: Icon(Icons.percent)))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: months, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durée (mois)', prefixIcon: Icon(Icons.timelapse)))),
                ]),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(context: d, initialDate: first, firstDate: DateTime(2000), lastDate: DateTime(2100));
                    if (p != null) set(() => first = p);
                  },
                  icon: const Icon(Icons.event),
                  label: Text('Première échéance : ${first.day.toString().padLeft(2, '0')}/${first.month.toString().padLeft(2, '0')}/${first.year}'),
                ),
                const SizedBox(height: 10),
                SegmentedButton<RepaymentMode>(
                  segments: const [
                    ButtonSegment(value: RepaymentMode.constantPayment, label: Text('Échéance constante')),
                    ButtonSegment(value: RepaymentMode.constantPrincipal, label: Text('Capital constant')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => set(() => mode = s.first),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Insérer')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final text = amount.text;
      final low = text.toLowerCase();
      final cur = currencyByCode(low.contains('chf') ? 'CHF' : low.contains('£') || low.contains('gbp') ? 'GBP' : low.contains('cad') ? 'CAD' : low.contains('\$') || low.contains('usd') ? 'USD' : 'EUR');
      final rows = buildSchedule(
        principal: parseAmount(text),
        annualRatePercent: double.tryParse(rate.text.replaceAll(',', '.')) ?? 0,
        months: int.tryParse(months.text) ?? 0,
        firstDate: first,
        mode: mode,
      );
      if (rows.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Indiquez un montant et une durée valides.')));
        }
      } else {
        doc.insertRepaymentSchedule(rows, cur);
      }
    }
    for (final c in [amount, rate, months]) {
      Future.delayed(const Duration(milliseconds: 500), c.dispose);
    }
  }

  Future<void> _columnsDialog(BuildContext context) async {
    if (doc.activeParagraph == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Placez d’abord le curseur dans un paragraphe.')));
      return;
    }
    var n = doc.activeColumns;
    var scope = 'run';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Colonnes de texte'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Le texte coule d’une colonne à l’autre ; sur la dernière page, les colonnes sont équilibrées.', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('1 colonne')),
                  ButtonSegment(value: 2, label: Text('2 colonnes')),
                  ButtonSegment(value: 3, label: Text('3 colonnes')),
                ],
                selected: {n},
                onSelectionChanged: (v) => setS(() => n = v.first),
              ),
              const SizedBox(height: 12),
              const Text('Appliquer à :', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: 'one',
                groupValue: scope,
                onChanged: (v) => setS(() => scope = v!),
                title: const Text('Ce paragraphe seulement'),
              ),
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: 'run',
                groupValue: scope,
                onChanged: (v) => setS(() => scope = v!),
                title: const Text('Les paragraphes qui l’entourent (jusqu’au tableau ou saut de page)'),
              ),
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: 'all',
                groupValue: scope,
                onChanged: (v) => setS(() => scope = v!),
                title: const Text('Tout le document'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Appliquer')),
          ],
        ),
      ),
    );
    if (ok == true) doc.setColumns(n, scope: scope);
  }

  Future<void> _coverDialog(BuildContext context) async {
    final title = TextEditingController();
    final sub = TextEditingController();
    final org = TextEditingController();
    final now = DateTime.now();
    final date = TextEditingController(text: '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Page de garde'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, autofocus: true, decoration: const InputDecoration(labelText: 'Titre du document')),
            const SizedBox(height: 10),
            TextField(controller: sub, decoration: const InputDecoration(labelText: 'Sous-titre (facultatif)')),
            const SizedBox(height: 10),
            TextField(controller: org, decoration: const InputDecoration(labelText: 'Entreprise ou organisation (facultatif)')),
            const SizedBox(height: 10),
            TextField(controller: date, decoration: const InputDecoration(labelText: 'Date')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Insérer au début')),
        ],
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      doc.insertCoverPage(title: title.text.trim(), subtitle: sub.text.trim(), organisation: org.text.trim(), date: date.text.trim());
    }
    for (final c in [title, sub, org, date]) {
      Future.delayed(const Duration(milliseconds: 500), c.dispose);
    }
  }

  Future<void> _fillDialog(BuildContext context) async {
    const colors = <int>[0xFFE4EAF2, 0xFFFFF3CD, 0xFFDDF0E1, 0xFFFBE0DC, 0xFFEADCF4, 0xFFEDEDED, 0xFF1F3A6E, 0xFF2F6F4F];
    final res = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Couleur de fond du tableau'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Cellule sélectionnée'),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in colors) _swatch(d, 'fill:$c', c),
            ActionChip(label: const Text('Aucune'), onPressed: () => Navigator.of(d).pop('fill:none')),
          ]),
          const SizedBox(height: 14),
          const Text('Toute la ligne'),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in colors) _swatch(d, 'fillRow:$c', c),
            ActionChip(label: const Text('Aucune'), onPressed: () => Navigator.of(d).pop('fillRow:none')),
          ]),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Fermer'))],
      ),
    );
    if (res != null) doc.tableOp(res);
  }

  Future<void> _linkDialog(BuildContext context) async {
    final ctrl = TextEditingController(text: (doc.currentStyle.link ?? '').replaceFirst('mailto:', ''));
    String? err;
    final res = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Lien'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sélectionnez d’abord le texte qui portera le lien, puis saisissez l’adresse.', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('link-field'),
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(labelText: 'Adresse web ou e-mail', hintText: 'exemple.fr ou nom@exemple.fr', errorText: err),
            ),
          ]),
          actions: [
            if (doc.currentStyle.link != null) TextButton(onPressed: () => Navigator.of(d).pop('@remove'), child: const Text('Retirer le lien')),
            TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                final n = normalizeLink(ctrl.text);
                if (n == null) {
                  setS(() => err = 'Adresse non valide.');
                  return;
                }
                Navigator.of(d).pop(n);
              },
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ),
    );
    if (res == null) return;
    if (res == '@remove') {
      doc.applyCharStyle((s) => s.copyWith(clearLink: true, color: 0xFF000000, underline: false));
    } else {
      doc.applyCharStyle((s) => s.copyWith(link: res, color: kLinkColor, underline: true));
    }
  }

  Future<void> _widthsDialog(BuildContext context) async {
    final t = doc.activeTable;
    if (t == null) return;
    final ctrls = [for (final w in t.widthPercents) TextEditingController(text: w.toStringAsFixed(0))];
    String? err;
    final res = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Largeur des colonnes'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Largeur de chaque colonne, en pourcentage de la largeur du tableau. Le total est ramené à 100 %.', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < ctrls.length; i++)
                  SizedBox(
                    width: 100,
                    child: TextField(
                      key: ValueKey('col-width-$i'),
                      controller: ctrls[i],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: 'Colonne ${i + 1}', suffixText: '%'),
                    ),
                  ),
              ]),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: Colors.red, fontSize: 12))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(d).pop('equalWidths'), child: const Text('Égaliser')),
            TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                final v = [for (final c in ctrls) double.tryParse(c.text.replaceAll(',', '.')) ?? 0];
                if (v.any((x) => x < 3)) {
                  setS(() => err = 'Chaque colonne doit faire au moins 3 %.');
                  return;
                }
                Navigator.of(d).pop('widths:${v.join(',')}');
              },
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ),
    );
    if (res != null) doc.tableOp(res);
  }

  Widget _swatch(BuildContext d, String value, int color) => InkWell(
        onTap: () => Navigator.of(d).pop(value),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: Color(color), border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(6)),
        ),
      );

  Future<void> _insert(BuildContext context, String v) async {
    switch (v) {
      case 'image':
      case 'logo':
        final logo = v == 'logo';
        final a = await pickAsset(context,
            initialKind: logo ? 'logo' : 'image', title: logo ? 'Insérer un logo' : 'Insérer une image');
        if (a == null) return;
        doc.addImage(a.id, a.aspect, slot: logo ? Slot.topLeft : Slot.center, width: logo ? 100 : 220, name: a.name);
      case 'stamp':
        final a = await pickAsset(context, initialKind: 'stamp', title: 'Insérer un cachet');
        if (a == null) return;
        doc.addImage(a.id, a.aspect, slot: Slot.bottomRight, width: 130, front: true, name: a.name);
      case 'signature':
        await showSignatureInsert(context, doc);
      case 'cover':
        await _coverDialog(context);
      case 'schedule':
        await _scheduleDialog(context);
      case 'toc':
        doc.insertOrUpdateTableOfContents();
      case 'draft':
        doc.toggleDraftWatermark();
      case 'paste':
        onPasteImage?.call();
      case 'fillDialog':
        await _fillDialog(context);
      case 'widthsDialog':
        await _widthsDialog(context);
      case 'columns':
        await _columnsDialog(context);
      case 'layers':
        onOpenLayers?.call();
      case 'pagebreak':
        doc.insertPageBreak();
      case 'table':
        var rows = 3;
        var cols = 3;
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (_, setState) => AlertDialog(
              title: const Text('Insérer un tableau'),
              content: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: rows,
                      decoration: const InputDecoration(labelText: 'Lignes'),
                      items: [
                        for (var i = 1; i <= 30; i++)
                          DropdownMenuItem(value: i, child: Text('$i'))
                      ],
                      onChanged: (x) => setState(() => rows = x ?? rows),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: cols,
                      decoration: const InputDecoration(labelText: 'Colonnes'),
                      items: [
                        for (var i = 1; i <= 8; i++)
                          DropdownMenuItem(value: i, child: Text('$i'))
                      ],
                      onChanged: (x) => setState(() => cols = x ?? cols),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Annuler')),
                FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text('Insérer')),
              ],
            ),
          ),
        );
        if (ok == true) doc.insertTable(rows, cols);
      default:
        doc.tableOp(v);
    }
  }

  Future<void> _pageSetup(BuildContext context) async {
    final s = doc.model.setup;
    var landscape = s.landscape;
    var numbers = s.showPageNumbers;
    String mm(double pt) => (pt * _mmPerPt).toStringAsFixed(0);
    final top = TextEditingController(text: mm(s.marginTop));
    final bottom = TextEditingController(text: mm(s.marginBottom));
    final left = TextEditingController(text: mm(s.marginLeft));
    final right = TextEditingController(text: mm(s.marginRight));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: const Text('Mise en page (A4)'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Portrait')),
                      ButtonSegment(value: true, label: Text('Paysage')),
                    ],
                    selected: {landscape},
                    onSelectionChanged: (v) => setState(() => landscape = v.first),
                  ),
                  const SizedBox(height: 14),
                  const Text('Marges (mm)'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final e in const {
                      'Au ras du bord': 5,
                      'Étroites': 12,
                      'Normales': 25,
                      'Larges': 35,
                    }.entries)
                      ActionChip(
                        label: Text('${e.key} (${e.value} mm)', style: const TextStyle(fontSize: 12)),
                        onPressed: () => setState(() {
                          for (final c in [top, bottom, left, right]) {
                            c.text = '${e.value}';
                          }
                        }),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _num(top, 'Haut')),
                    const SizedBox(width: 8),
                    Expanded(child: _num(bottom, 'Bas')),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _num(left, 'Gauche')),
                    const SizedBox(width: 8),
                    Expanded(child: _num(right, 'Droite')),
                  ]),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Numéroter les pages'),
                    value: numbers,
                    onChanged: (v) => setState(() => numbers = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Appliquer')),
          ],
        ),
      ),
    );
    double parse(TextEditingController c, double fallback) {
      final v = double.tryParse(c.text.replaceAll(',', '.'));
      if (v == null) return fallback;
      return (v.clamp(3, 80) / _mmPerPt).toDouble();
    }

    if (ok == true) {
      doc.updatePageSetup((st) {
        st.landscape = landscape;
        st.showPageNumbers = numbers;
        st.marginTop = parse(top, st.marginTop);
        st.marginBottom = parse(bottom, st.marginBottom);
        st.marginLeft = parse(left, st.marginLeft);
        st.marginRight = parse(right, st.marginRight);
      });
    }
    // Libération différée : le dialogue joue encore son animation de fermeture.
    Future.delayed(const Duration(milliseconds: 500), () {
      for (final c in [top, bottom, left, right]) {
        c.dispose();
      }
    });
  }

  Widget _num(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      );
}
