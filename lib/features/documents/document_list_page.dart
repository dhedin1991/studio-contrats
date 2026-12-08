import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';
import 'document_repository.dart';

/// Crée un document après avoir demandé son titre et sa catégorie, puis l'ouvre.
Future<void> promptNewDocument(BuildContext context, WidgetRef ref,
    {String initialCategory = 'document'}) async {
  final titleCtrl = TextEditingController();
  var category = initialCategory;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (_, setState) => AlertDialog(
        title: const Text('Nouveau document'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Titre'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final e in docCategories.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => category = v ?? category),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Créer')),
        ],
      ),
    ),
  );
  final title = titleCtrl.text;
  Future.delayed(const Duration(milliseconds: 500), titleCtrl.dispose);
  if (ok != true) return;
  try {
    final doc = await ref
        .read(documentRepositoryProvider)
        .create(title: title, category: category);
    ref.read(documentsRevisionProvider.notifier).state++;
    ref
        .read(workspaceProvider.notifier)
        .openSection(Section.editor, docId: doc.id, title: doc.title);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Création impossible : $e')));
    }
  }
}

void openDocument(WidgetRef ref, DocumentRecord doc) {
  ref
      .read(workspaceProvider.notifier)
      .openSection(Section.editor, docId: doc.id, title: doc.title);
}

class DocumentTile extends ConsumerWidget {
  const DocumentTile({super.key, required this.doc});

  final DocumentRecord doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(documentRepositoryProvider);
    void refresh() => ref.read(documentsRevisionProvider.notifier).state++;

    Future<void> rename() async {
      final ctrl = TextEditingController(text: doc.title);
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Renommer'),
          content: TextField(controller: ctrl, autofocus: true),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Renommer')),
          ],
        ),
      );
      final name = ctrl.text;
      Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
      if (ok == true) {
        await repo.rename(doc.id, name);
        refresh();
      }
    }

    Future<void> remove() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Supprimer ce document ?'),
          content: Text('« ${doc.title} » sera supprimé définitivement.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Supprimer')),
          ],
        ),
      );
      if (ok == true) {
        await repo.delete(doc.id);
        refresh();
      }
    }

    return ListTile(
      dense: true,
      leading: Icon(Section.documents.icon),
      title: Text(doc.title, overflow: TextOverflow.ellipsis),
      subtitle: Text('${doc.categoryLabel} · ${doc.statusLabel} · ${formatDateTime(doc.updatedAt)}'),
      onTap: () => openDocument(ref, doc),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: doc.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
            icon: Icon(doc.favorite ? Icons.star : Icons.star_outline,
                color: doc.favorite ? Theme.of(context).colorScheme.secondary : null),
            onPressed: () async {
              await repo.setFavorite(doc.id, !doc.favorite);
              refresh();
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'rename') {
                await rename();
              } else if (v == 'status') {
                await repo.setStatus(doc.id, doc.isFinal ? kStatusDraft : kStatusDone);
                refresh();
              } else {
                await remove();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Renommer')),
              PopupMenuItem(
                  value: 'status',
                  child: Text(doc.isFinal ? 'Remettre en brouillon' : 'Marquer comme finalisé')),
              const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
            ],
          ),
        ],
      ),
    );
  }
}

class DocumentListPage extends ConsumerStatefulWidget {
  const DocumentListPage({
    super.key,
    required this.title,
    this.categories = const [],
    this.favoritesOnly = false,
  });

  final String title;
  final List<String> categories;
  final bool favoritesOnly;

  @override
  ConsumerState<DocumentListPage> createState() => _DocumentListPageState();
}

class _DocumentListPageState extends ConsumerState<DocumentListPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filter = (
      query: _query,
      favorites: widget.favoritesOnly,
      categories: widget.categories.join(','),
    );
    final docs = ref.watch(documentsProvider(filter));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(widget.title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              if (!widget.favoritesOnly)
                FilledButton.icon(
                  onPressed: () => promptNewDocument(context, ref,
                      initialCategory:
                          widget.categories.isEmpty ? 'document' : widget.categories.first),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nouveau'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Rechercher un document',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: docs.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Erreur : $e')),
              data: (list) => list.isEmpty
                  ? const Center(child: Text('Aucun document pour le moment.'))
                  : Card(
                      child: ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (_, i) => DocumentTile(doc: list[i]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
