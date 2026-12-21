import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import '../assets/asset_picker.dart';

/// Carte « Mon logo » des assistants de facture et de virement.
class BillingLogoCard extends ConsumerWidget {
  const BillingLogoCard({super.key, required this.assetId, required this.image, required this.onChanged});

  final String? assetId;
  final ui.Image? image;
  final void Function(String? assetId, ui.Image? image) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return FormCard(
      title: 'Mon logo',
      icon: Icons.image_outlined,
      help: 'Facultatif. Choisissez un logo de votre bibliothèque (ou importez-en un). Dans l’éditeur, vous pourrez le déplacer, le redimensionner, le remplacer ou ajouter d’autres images, cachets et signatures.',
      children: [
        Row(children: [
          Container(
            width: 72,
            height: 48,
            decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(8)),
            child: image == null ? Icon(Icons.add_photo_alternate_outlined, color: scheme.onSurfaceVariant) : RawImage(image: image, fit: BoxFit.contain),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final a = await pickAsset(context, initialKind: 'logo', title: 'Choisir mon logo');
              if (a == null) return;
              final img = await ref.read(assetImageProvider(a.id).future);
              onChanged(a.id, img);
            },
            icon: const Icon(Icons.folder_open_outlined, size: 18),
            label: Text(assetId == null ? 'Choisir mon logo' : 'Changer le logo'),
          ),
          if (assetId != null) IconButton(tooltip: 'Retirer le logo', onPressed: () => onChanged(null, null), icon: const Icon(Icons.close)),
        ]),
      ],
    );
  }
}
