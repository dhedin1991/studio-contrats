import 'package:flutter/material.dart';
import '../../core/widgets/form_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../documents/document_list_page.dart' show ViewToggle;
import 'asset_import.dart';
import 'asset_repository.dart';
import 'samples.dart';

/// Bibliothèque graphique : images, logos ou arrière-plans (liste ou colonnes).
class AssetLibraryPage extends ConsumerWidget {
  const AssetLibraryPage({super.key, required this.kind});

  final String kind;

  Future<void> _rename(BuildContext context, WidgetRef ref, AssetRecord a) async {
    final ctrl = TextEditingController(text: a.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Renommer'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Renommer')),
        ],
      ),
    );
    final name = ctrl.text;
    Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (ok == true) {
      await ref.read(assetRepositoryProvider).rename(a.id, name);
      ref.read(assetsRevisionProvider.notifier).state++;
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, AssetRecord a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer cette image ?'),
        content: Text('« ${a.name} » sera supprimée de la bibliothèque. '
            'Les documents qui l’utilisent afficheront un cadre vide.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(assetRepositoryProvider).delete(a.id);
      ref.read(assetsRevisionProvider.notifier).state++;
    }
  }

  Future<void> _addSamples(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(assetRepositoryProvider);
    for (var i = 0; i < kSampleBackgrounds.length; i++) {
      final bytes = await renderSampleBackground(i);
      await importImageBytes(repo, kind: 'background', name: kSampleBackgrounds[i], bytes: bytes);
    }
    ref.read(assetsRevisionProvider.notifier).state++;
  }

  List<PopupMenuEntry<String>> _menu() => [
        const PopupMenuItem(value: 'rename', child: Text('Renommer')),
        for (final e in kAssetKinds.entries)
          if (e.key != kind) PopupMenuItem(value: 'move:${e.key}', child: Text('Déplacer vers « ${e.value} »')),
        const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
      ];

  Future<void> _handle(BuildContext context, WidgetRef ref, AssetRecord a, String v) async {
    if (v == 'rename') {
      await _rename(context, ref, a);
    } else if (v == 'delete') {
      await _delete(context, ref, a);
    } else if (v.startsWith('move:')) {
      await ref.read(assetRepositoryProvider).setKind(a.id, v.substring(5));
      ref.read(assetsRevisionProvider.notifier).state++;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final assets = ref.watch(assetsProvider(kind));
    final mode = ref.watch(settingsProvider.select((s) => s.viewMode));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(kAssetKinds[kind] ?? '',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            const ViewToggle(),
            const SizedBox(width: 8),
            if (kind == 'background') ...[
              OutlinedButton.icon(
                onPressed: () => _addSamples(context, ref),
                icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                label: const Text('Exemples'),
              ),
              const SizedBox(width: 6),
            ],
            FilledButton.icon(
              onPressed: () => importImages(context, ref, kind: kind),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: const Text('Importer'),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
              'Formats : PNG, JPEG, WebP, GIF, BMP. Les images restent sur cet appareil, hors connexion.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          Expanded(
            child: assets.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Erreur : $e')),
              data: (list) {
                if (list.isEmpty) {
                  return Center(
                      child: Text('Aucune image. Utilisez « Importer » pour en ajouter.',
                          style: TextStyle(color: scheme.onSurfaceVariant)));
                }
                if (mode == ViewMode.grid) {
                  return GridView.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 170, mainAxisExtent: 190, crossAxisSpacing: 10, mainAxisSpacing: 10),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final a = list[i];
                      return Card(
                        margin: EdgeInsets.zero,
                        child: Column(children: [
                          Expanded(
                              child: Padding(
                                  padding: const EdgeInsets.all(6), child: AssetThumb(id: a.id))),
                          Row(children: [
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(a.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12))),
                            PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                iconSize: 18,
                                onSelected: (v) => _handle(context, ref, a, v),
                                itemBuilder: (_) => _menu()),
                          ]),
                        ]),
                      );
                    },
                  );
                }
                return AdaptiveList(
                  itemCount: list.length,
                  itemHeight: 64,
                  gap: 6,
                  itemBuilder: (_, i) {
                    final a = list[i];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        dense: true,
                        leading: SizedBox(width: 44, height: 44, child: AssetThumb(id: a.id, cacheWidth: 100)),
                        title: Text(a.name, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${a.width} × ${a.height} px'),
                        trailing: PopupMenuButton<String>(
                            onSelected: (v) => _handle(context, ref, a, v),
                            itemBuilder: (_) => _menu()),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
