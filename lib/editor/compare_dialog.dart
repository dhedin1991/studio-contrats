import 'package:flutter/material.dart';

import '../engine/diff.dart';

/// Affiche les différences entre une ancienne version et la version actuelle.
Future<void> showCompare(BuildContext context, {required String title, required String oldContent, required String currentContent}) {
  List<DiffLine>? lines;
  try {
    lines = compareDocuments(oldContent, currentContent);
  } catch (_) {
    lines = null;
  }
  final added = lines?.where((l) => l.kind == DiffKind.added).length ?? 0;
  final removed = lines?.where((l) => l.kind == DiffKind.removed).length ?? 0;
  return showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 560,
        child: lines == null
            ? const Text('Cette version ne peut pas être lue.')
            : added + removed == 0
                ? const Text('Aucune différence de texte : les deux versions contiennent les mêmes paragraphes et tableaux.')
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$removed ligne(s) supprimée(s) · $added ligne(s) ajoutée(s) depuis cette version', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [for (final l in lines) _row(l)],
                      ),
                    ),
                  ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Fermer'))],
    ),
  );
}

Widget _row(DiffLine l) {
  final (bg, mark, deco) = switch (l.kind) {
    DiffKind.added => (const Color(0x332E9E5B), '+', TextDecoration.none),
    DiffKind.removed => (const Color(0x33D64545), '−', TextDecoration.lineThrough),
    DiffKind.same => (Colors.transparent, ' ', TextDecoration.none),
  };
  return Container(
    key: ValueKey('diff-${l.kind.name}'),
    color: bg,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 16, child: Text(mark, style: const TextStyle(fontWeight: FontWeight.w700))),
      Expanded(child: Text(l.text, style: TextStyle(fontSize: 13, decoration: deco, color: l.kind == DiffKind.same ? Colors.grey : null))),
    ]),
  );
}
