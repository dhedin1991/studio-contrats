import 'package:flutter/material.dart';

import '../engine/design.dart';
import '../features/templates/new_document_wizard.dart' show sampleForDesign;
import '../features/templates/page_thumb.dart';
import 'doc_controller.dart';

/// Change le design de page du document en cours (le texte n'est jamais modifié).
Future<void> showDesignDialog(BuildContext context, DocController doc) async {
  var design = doc.model.designId;
  var palette = doc.model.designPalette;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(builder: (context, setState) {
      final scheme = Theme.of(context).colorScheme;
      final ids = [kNoDesign, ...kDesigns.map((x) => x.id)];
      return AlertDialog(
        title: const Text('Design du document'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cadres, bandeaux, polices et couleurs des titres. Votre texte ne change pas.',
                  style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              SizedBox(
                height: 190,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ids.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final id = ids[i];
                    final sel = id == design;
                    return GestureDetector(
                      key: ValueKey('design-$id'),
                      onTap: () => setState(() => design = id),
                      child: Container(
                        width: 104,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: sel ? scheme.primary : scheme.outlineVariant, width: sel ? 2.5 : 1),
                        ),
                        child: Column(children: [
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.contain, child: PageThumb(model: sampleForDesign(id, palette), width: 200))),
                          const SizedBox(height: 4),
                          Text(designById(id)?.name ?? 'Sans design', style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in kPalettes)
                  Tooltip(
                    message: p.name,
                    child: GestureDetector(
                      key: ValueKey('palette-${p.id}'),
                      onTap: () => setState(() => palette = p.id),
                      child: Container(
                        width: 44,
                        height: 30,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: palette == p.id ? scheme.primary : Colors.transparent, width: 2.5),
                        ),
                        child: Row(children: [
                          Expanded(flex: 3, child: ColoredBox(color: Color(p.primary), child: const SizedBox.expand())),
                          Expanded(flex: 2, child: ColoredBox(color: Color(p.accent), child: const SizedBox.expand())),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Appliquer')),
        ],
      );
    }),
  );
  if (ok == true) doc.applyPageDesign(design, palette);
}
