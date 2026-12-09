import 'package:flutter/material.dart';

import '../engine/model.dart';
import '../engine/templates.dart' show kStandardFields;
import 'doc_controller.dart';

/// Champs automatiques : on les remplit une fois, ils apparaissent partout où {{champ}} est écrit.
Future<void> showFieldsDialog(BuildContext context, DocController doc) =>
    showDialog<void>(context: context, builder: (_) => _FieldsDialog(doc: doc));

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({required this.doc});
  final DocController doc;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  final Map<String, TextEditingController> _c = {};
  final _custom = TextEditingController();
  String? _info;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    _custom.dispose();
    super.dispose();
  }

  DocModel get _model => widget.doc.snapshot();

  List<String> _keys() {
    final k = [..._model.fieldKeys];
    for (final e in _model.fields.keys) {
      if (!k.contains(e)) k.add(e);
    }
    return k;
  }

  void _insert(String key) {
    final ok = widget.doc.insertAtCursor('{{$key}}');
    setState(() => _info = ok
        ? '« {{$key}} » inséré. Renseignez sa valeur ci-dessous.'
        : 'Cliquez d’abord dans le texte, à l’endroit voulu, puis choisissez le champ.');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final keys = _keys();
    return AlertDialog(
      title: const Text('Champs automatiques'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Insérer un champ à l’endroit du curseur', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final e in kStandardFields.entries)
                ActionChip(label: Text(e.value, style: const TextStyle(fontSize: 12)), onPressed: () => _insert(e.key)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: _custom,
                      decoration: const InputDecoration(isDense: true, labelText: 'Autre champ (ex. immatriculation)'))),
              const SizedBox(width: 8),
              OutlinedButton(
                  onPressed: () {
                    final k = DocModel.fieldKey(_custom.text);
                    if (k.isEmpty) return;
                    _custom.clear();
                    _insert(k);
                  },
                  child: const Text('Insérer')),
            ]),
            if (_info != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_info!, style: TextStyle(fontSize: 12, color: scheme.primary))),
            const Divider(height: 24),
            const Text('Valeurs', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Un champ laissé vide reste visible dans l’aperçu sous la forme {{nom}}.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            if (keys.isEmpty)
              Text('Aucun champ dans ce document.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final k in keys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _c.putIfAbsent(k, () => TextEditingController(text: widget.doc.model.fields[k] ?? '')),
                    decoration: InputDecoration(isDense: true, labelText: kStandardFields[k] ?? k.replaceAll('_', ' '), helperText: '{{$k}}'),
                    onChanged: (v) {
                      widget.doc.model.fields[k] = v;
                      widget.doc.fieldsChanged();
                    },
                  ),
                ),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => setState(() {}),
            child: const Text('Actualiser la liste')),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fermer')),
      ],
    );
  }
}
