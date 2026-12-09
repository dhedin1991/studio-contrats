import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'asset_import.dart';
import 'asset_repository.dart';

/// Choisir une image de la bibliothèque (ou en importer une nouvelle).
Future<AssetRecord?> pickAsset(BuildContext context, {String initialKind = 'image', String title = 'Choisir une image'}) {
  return showDialog<AssetRecord>(
    context: context,
    builder: (_) => _AssetPickerDialog(initialKind: initialKind, title: title),
  );
}

class _AssetPickerDialog extends ConsumerStatefulWidget {
  const _AssetPickerDialog({required this.initialKind, required this.title});

  final String initialKind;
  final String title;

  @override
  ConsumerState<_AssetPickerDialog> createState() => _AssetPickerDialogState();
}

class _AssetPickerDialogState extends ConsumerState<_AssetPickerDialog> {
  late String _kind = widget.initialKind;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(assetsProvider(_kind));
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        height: 380,
        child: Column(children: [
          Wrap(spacing: 6, children: [
            for (final e in {...kAssetKinds, ...kStudioKinds}.entries)
              ChoiceChip(
                label: Text(e.value, style: const TextStyle(fontSize: 12)),
                selected: _kind == e.key,
                onSelected: (_) => setState(() => _kind = e.key),
              ),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: list.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Erreur : $e')),
              data: (items) => items.isEmpty
                  ? Center(
                      child: Text('Aucune image ici. Importez-en une.',
                          style: TextStyle(color: scheme.onSurfaceVariant)))
                  : GridView.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 110, mainAxisExtent: 118, crossAxisSpacing: 8, mainAxisSpacing: 8),
                      itemCount: items.length,
                      itemBuilder: (_, i) => InkWell(
                        onTap: () => Navigator.of(context).pop(items[i]),
                        child: Container(
                          decoration: BoxDecoration(
                              border: Border.all(color: scheme.outline),
                              borderRadius: BorderRadius.circular(4)),
                          padding: const EdgeInsets.all(4),
                          child: Column(children: [
                            Expanded(child: AssetThumb(id: items[i].id, cacheWidth: 160)),
                            Text(items[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11)),
                          ]),
                        ),
                      ),
                    ),
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        OutlinedButton.icon(
          onPressed: () async {
            final added = await importImages(context, ref, kind: _kind);
            if (added.isNotEmpty && context.mounted) Navigator.of(context).pop(added.first);
          },
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
          label: const Text('Importer…'),
        ),
      ],
    );
  }
}
