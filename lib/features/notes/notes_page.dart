import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import 'notes_repository.dart';

/// Bloc-notes intégré : liste de notes à gauche, éditeur à droite, enregistrement automatique.
class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late final NotesRepository _repo;
  String? _id;
  Timer? _debounce;
  bool _dirty = false;
  bool _showEditor = false;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(notesRepositoryProvider);
  }

  Future<void> _flush() async {
    _debounce?.cancel();
    final id = _id;
    if (id == null || !_dirty) return;
    _dirty = false;
    await _repo.update(id, title: _title.text, content: _body.text);
  }

  void _changed() {
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      await _flush();
      if (mounted) ref.read(notesRevisionProvider.notifier).state++;
    });
  }

  Future<void> _select(Note n) async {
    await _flush();
    _id = n.id;
    _title.text = n.title;
    _body.text = n.content;
    setState(() => _showEditor = true);
  }

  Future<void> _create() async {
    await _flush();
    final n = await _repo.create();
    ref.read(notesRevisionProvider.notifier).state++;
    await _select(n);
  }

  Future<void> _delete() async {
    final id = _id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer cette note ?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    _debounce?.cancel();
    _dirty = false;
    await _repo.delete(id);
    _id = null;
    _title.clear();
    _body.clear();
    if (mounted) {
      ref.read(notesRevisionProvider.notifier).state++;
      setState(() => _showEditor = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final id = _id;
    if (id != null && _dirty) {
      _repo.update(id, title: _title.text, content: _body.text);
    }
    Future.delayed(const Duration(milliseconds: 500), () {
      _title.dispose();
      _body.dispose();
    });
    super.dispose();
  }

  Widget _list(List<Note> notes) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Nouvelle note')),
          ),
        ),
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Text('Aucune note.', style: TextStyle(color: scheme.onSurfaceVariant)))
              : ListView.builder(
                  itemCount: notes.length,
                  itemBuilder: (_, i) {
                    final n = notes[i];
                    return ListTile(
                      dense: true,
                      selected: n.id == _id,
                      title: Text(n.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(formatShort(n.updatedAt)),
                      onTap: () => _select(n),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _editor(bool narrow) {
    if (_id == null) {
      return Center(
          child: Text('Choisissez ou créez une note.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));
    }
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              if (narrow)
                IconButton(
                    tooltip: 'Retour',
                    onPressed: () async {
                      await _flush();
                      if (mounted) setState(() => _showEditor = false);
                    },
                    icon: const Icon(Icons.arrow_back, size: 18)),
              Expanded(
                child: TextField(
                  controller: _title,
                  onChanged: (_) => _changed(),
                  decoration: const InputDecoration(hintText: 'Titre'),
                ),
              ),
              IconButton(
                  tooltip: 'Supprimer',
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline, size: 18)),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TextField(
              controller: _body,
              onChanged: (_) => _changed(),
              expands: true,
              maxLines: null,
              minLines: null,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(hintText: 'Écrivez votre note…'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesListProvider).valueOrNull ?? const <Note>[];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 520) {
        return _showEditor ? _editor(true) : _list(notes);
      }
      return Row(children: [
        SizedBox(width: 210, child: _list(notes)),
        const VerticalDivider(width: 1),
        Expanded(child: _editor(false)),
      ]);
    });
  }
}
