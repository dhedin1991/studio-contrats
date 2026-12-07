import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'document_repository.dart';

/// Emplacement de l'éditeur A4 (phase 2). Affiche pour l'instant les informations du document.
class EditorPlaceholder extends ConsumerWidget {
  const EditorPlaceholder({super.key, required this.docId});

  final String docId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<DocumentRecord?>(
      future: ref.read(documentRepositoryProvider).get(docId),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final doc = snap.data;
        if (doc == null) {
          return const Center(child: Text('Document introuvable.'));
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.edit_document, size: 44, color: scheme.primary),
              const SizedBox(height: 14),
              Text(doc.title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(doc.categoryLabel,
                  style: TextStyle(color: scheme.onSurface.withAlpha(150))),
              const SizedBox(height: 14),
              Text("Éditeur A4 — Phase 2 (moteur documentaire)",
                  style: TextStyle(color: scheme.onSurface.withAlpha(150))),
            ],
          ),
        );
      },
    );
  }
}
