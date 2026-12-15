import 'package:flutter/material.dart';

import '../engine/model.dart';
import '../features/documents/document_repository.dart';

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _preview(String content) {
  try {
    final m = DocModel.fromJsonString(content);
    for (final b in m.blocks) {
      if (b is Paragraph && b.text.trim().isNotEmpty) {
        final s = b.text.trim();
        return s.length > 70 ? '${s.substring(0, 70)}…' : s;
      }
    }
  } catch (_) {}
  return '(page vide)';
}

/// Liste des versions d'un document. Retourne la version choisie, ou null.
Future<DocVersion?> showVersionHistory(BuildContext context, List<DocVersion> versions) {
  return showDialog<DocVersion>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Historique des versions'),
      content: SizedBox(
        width: 460,
        child: versions.isEmpty
            ? const Text('Aucune version enregistrée pour le moment. Les versions sont créées automatiquement pendant que vous écrivez.')
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Revenir à une version ne perd rien : l\'état actuel est lui aussi gardé dans l\'historique.',
                    style: TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: versions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final v = versions[i];
                      return ListTile(
                        key: ValueKey('version-$i'),
                        dense: true,
                        title: Text(_fmt(v.createdAt)),
                        subtitle: Text(_preview(v.content), maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: TextButton(
                            onPressed: () => Navigator.of(d).pop(v), child: const Text('Restaurer')),
                      );
                    },
                  ),
                ),
              ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Fermer'))],
    ),
  );
}
