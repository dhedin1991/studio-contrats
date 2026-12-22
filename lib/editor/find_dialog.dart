import 'package:flutter/material.dart';

import '../engine/find_replace.dart';
import 'doc_controller.dart';

/// Fenêtre « Rechercher et remplacer » (Ctrl+F / Ctrl+H).
Future<void> showFindReplace(BuildContext context, DocController doc, {bool replace = true}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black26,
    builder: (_) => _FindReplace(doc: doc, showReplace: replace),
  );
}

class _FindReplace extends StatefulWidget {
  const _FindReplace({required this.doc, required this.showReplace});
  final DocController doc;
  final bool showReplace;

  @override
  State<_FindReplace> createState() => _FindReplaceState();
}

class _FindReplaceState extends State<_FindReplace> {
  final _find = TextEditingController();
  final _repl = TextEditingController();
  bool _case = false;
  String? _message;

  int get _count => countMatches(widget.doc.snapshot(), _find.text, matchCase: _case);

  void _do(int limit) {
    final n = widget.doc.replaceText(_find.text, _repl.text, matchCase: _case, limit: limit);
    setState(() => _message = n == 0 ? 'Aucune occurrence trouvée.' : (n == 1 ? '1 remplacement effectué.' : '$n remplacements effectués.'));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = _find.text.isEmpty ? null : _count;
    return AlertDialog(
      title: Text(widget.showReplace ? 'Rechercher et remplacer' : 'Rechercher'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _find,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Rechercher',
              prefixIcon: const Icon(Icons.search),
              suffixText: n == null ? null : (n == 0 ? 'Aucun résultat' : '$n résultat${n > 1 ? 's' : ''}'),
            ),
            onChanged: (_) => setState(() => _message = null),
          ),
          if (widget.showReplace) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _repl,
              decoration: const InputDecoration(labelText: 'Remplacer par', prefixIcon: Icon(Icons.find_replace)),
              onChanged: (_) => setState(() => _message = null),
            ),
          ],
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _case,
            onChanged: (v) => setState(() {
              _case = v ?? false;
              _message = null;
            }),
            title: const Text('Respecter les majuscules et minuscules'),
          ),
          if (_message != null) Text(_message!, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Le remplacement conserve la mise en forme. Vous pouvez l’annuler avec Ctrl+Z.',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fermer')),
        if (widget.showReplace) ...[
          OutlinedButton(onPressed: _find.text.isEmpty ? null : () => _do(1), child: const Text('Remplacer')),
          FilledButton(onPressed: _find.text.isEmpty ? null : () => _do(-1), child: const Text('Tout remplacer')),
        ],
      ],
    );
  }
}
