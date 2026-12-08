import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../editor/header_dialog.dart';
import '../../engine/elements.dart';
import '../documents/document_list_page.dart' show ViewToggle;
import 'asset_repository.dart';

/// « Mes en-têtes » : modèles d'en-tête personnels, réutilisables dans tous les documents.
class HeadersPage extends ConsumerStatefulWidget {
  const HeadersPage({super.key});

  @override
  ConsumerState<HeadersPage> createState() => _HeadersPageState();
}

class _HeadersPageState extends ConsumerState<HeadersPage> {
  final Map<String, ui.Image> _images = {};

  Future<void> _load(HeaderConfig c) async {
    final id = c.logoAssetId;
    if (id == null || _images.containsKey(id)) return;
    final img = await ref.read(assetImageProvider(id).future);
    if (img != null && mounted) setState(() => _images[id] = img);
  }

  Future<void> _create() async {
    final r = await showHeaderEditor(context, HeaderConfig(enabled: true, template: 0),
        images: _images, showEnableSwitch: false);
    if (r == null) return;
    final name = r.company.trim().isEmpty ? 'Mon en-tête' : r.company.trim();
    await ref.read(assetRepositoryProvider).saveHeaderPreset(name, jsonEncode(r.toJson()));
    ref.read(assetsRevisionProvider.notifier).state++;
  }

  Future<void> _delete(HeaderPreset p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer cet en-tête ?'),
        content: Text('« ${p.name} » sera supprimé de vos modèles. Les documents déjà créés ne changent pas.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(assetRepositoryProvider).deleteHeaderPreset(p.id);
      ref.read(assetsRevisionProvider.notifier).state++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final presets = ref.watch(headerPresetsProvider);
    final mode = ref.watch(settingsProvider.select((s) => s.viewMode));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Mes en-têtes',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          const ViewToggle(),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Créer un en-tête')),
        ]),
        const SizedBox(height: 4),
        Text('Dans un document : Calques ▸ En-tête, puis choisissez un de ces modèles.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Expanded(
          child: presets.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur : $e')),
            data: (list) {
              if (list.isEmpty) {
                return Center(
                    child: Text('Aucun en-tête enregistré.',
                        style: TextStyle(color: scheme.onSurfaceVariant)));
              }
              final configs = [
                for (final p in list) HeaderConfig.fromJson((jsonDecode(p.json) as Map).cast<String, Object?>())
              ];
              for (final c in configs) {
                _load(c);
              }
              Widget card(int i) => Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                              child: Text(list[i].name,
                                  style: const TextStyle(fontWeight: FontWeight.w600))),
                          IconButton(
                              tooltip: 'Supprimer',
                              iconSize: 18,
                              onPressed: () => _delete(list[i]),
                              icon: const Icon(Icons.delete_outline)),
                        ]),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: HeaderPreview(config: configs[i], images: _images, width: 300)),
                      ]),
                    ),
                  );
              if (mode == ViewMode.grid) {
                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 360, mainAxisExtent: 190, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  itemCount: list.length,
                  itemBuilder: (_, i) => card(i),
                );
              }
              return ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => card(i),
              );
            },
          ),
        ),
      ]),
    );
  }
}
