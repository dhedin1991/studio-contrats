import 'package:flutter/material.dart';

import '../engine/assistant.dart';
import 'doc_controller.dart';
import 'fields_dialog.dart';

/// Assistant de rédaction hors ligne : propose, l'utilisateur accepte ou refuse chaque suggestion.
Future<void> showAssistantDialog(BuildContext context, DocController doc) =>
    showDialog<void>(context: context, builder: (_) => _AssistantDialog(doc: doc));

class _AssistantDialog extends StatefulWidget {
  const _AssistantDialog({required this.doc});
  final DocController doc;

  @override
  State<_AssistantDialog> createState() => _AssistantDialogState();
}

class _AssistantDialogState extends State<_AssistantDialog> {
  final Set<String> _ignored = {};

  List<Suggestion> get _list =>
      [for (final s in analyze(widget.doc.snapshot())) if (!_ignored.contains(s.id)) s];

  void _apply(Suggestion s) {
    s.fix?.call(widget.doc.snapshot());
    widget.doc.modelEdited();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final list = _list;
    final fixable = list.where((s) => s.fix != null).toList();
    IconData icon(SuggestionKind k) => switch (k) {
          SuggestionKind.missing => Icons.report_problem_outlined,
          SuggestionKind.format => Icons.text_fields,
          SuggestionKind.structure => Icons.account_tree_outlined,
        };
    return AlertDialog(
      title: const Text('Assistant de rédaction'),
      content: SizedBox(
        width: 520,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              'Fonctionne hors connexion. Rien n’est modifié sans votre accord : acceptez ou ignorez chaque suggestion. '
              'La correction orthographique complète et la rédaction par intelligence artificielle ne sont pas incluses : elles demandent Internet ou un service payant.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 10),
          Flexible(
            child: list.isEmpty
                ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Aucune suggestion : le document semble en ordre.')))
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final s = list[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(icon(s.kind), size: 20, color: scheme.primary),
                        title: Text(s.message, style: const TextStyle(fontSize: 13)),
                        subtitle: Wrap(spacing: 8, children: [
                          if (s.fix != null)
                            TextButton(onPressed: () => _apply(s), child: Text(s.fixLabel ?? 'Corriger')),
                          if (s.id == 'fields')
                            TextButton(onPressed: () => showFieldsDialog(context, widget.doc), child: const Text('Ouvrir « Champs »')),
                          TextButton(onPressed: () => setState(() => _ignored.add(s.id)), child: const Text('Ignorer')),
                        ]),
                      );
                    },
                  ),
          ),
        ]),
      ),
      actions: [
        if (fixable.length > 1)
          TextButton(
              onPressed: () {
                final m = widget.doc.snapshot();
                for (final s in fixable) {
                  s.fix!(m);
                }
                widget.doc.modelEdited();
                setState(() {});
              },
              child: Text('Tout corriger (${fixable.length})')),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fermer')),
      ],
    );
  }
}
