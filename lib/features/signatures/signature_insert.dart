import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../editor/doc_controller.dart';
import '../../engine/signature.dart';
import '../assets/asset_repository.dart';

/// Choisit une disposition et les signatures à y placer, puis les insère dans le document
/// (chacune reste déplaçable, redimensionnable, orientable et supprimable).
Future<void> showSignatureInsert(BuildContext context, DocController doc) async {
  final result = await showDialog<(SignatureLayout, List<AssetRecord?>)>(
    context: context,
    builder: (_) => const _SignatureInsertDialog(),
  );
  if (result == null) return;
  insertSignatureLayout(doc, result.$1, result.$2);
}

/// Insère les signatures choisies aux emplacements de la disposition. Retourne le nombre inséré.
int insertSignatureLayout(DocController doc, SignatureLayout layout, List<AssetRecord?> picks) {
  var n = 0;
  final slots = layout.slots;
  for (var i = 0; i < slots.length && i < picks.length; i++) {
    final a = picks[i];
    if (a == null) continue;
    doc.addImage(a.id, a.aspect, slot: slots[i], width: layout.width, front: true, name: a.name);
    n++;
  }
  return n;
}

class _SignatureInsertDialog extends ConsumerStatefulWidget {
  const _SignatureInsertDialog();

  @override
  ConsumerState<_SignatureInsertDialog> createState() => _SignatureInsertDialogState();
}

class _SignatureInsertDialogState extends ConsumerState<_SignatureInsertDialog> {
  SignatureLayout _layout = SignatureLayout.bottomRight;
  final List<AssetRecord?> _picks = [null, null, null];

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(assetsProvider('signature')).valueOrNull ?? const <AssetRecord>[];
    return AlertDialog(
      title: const Text('Insérer des signatures'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final l in SignatureLayout.values)
              ChoiceChip(
                  label: Text(l.label, style: const TextStyle(fontSize: 12)),
                  selected: _layout == l,
                  onSelected: (_) => setState(() => _layout = l)),
          ]),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const Text('Aucune signature enregistrée. Créez-en une dans l’Atelier de signatures.')
          else
            for (var i = 0; i < _layout.slots.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DropdownButtonFormField<String?>(
                  initialValue: _picks[i]?.id,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _layout.slotNames[i], isDense: true),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('— (laisser vide)')),
                    for (final a in list) DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
                  ],
                  onChanged: (v) => setState(() => _picks[i] = v == null ? null : list.firstWhere((a) => a.id == v)),
                ),
              ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(
            onPressed: list.isEmpty ? null : () => Navigator.of(context).pop((_layout, [..._picks])),
            child: const Text('Insérer')),
      ],
    );
  }
}
