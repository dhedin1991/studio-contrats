import 'package:file_picker/file_picker.dart';
import '../../core/widgets/form_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';
import '../../export/docx_import.dart';
import '../../export/import_images.dart';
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

/// Ouvre un contrat existant (Word, PDF ou texte) pour le modifier librement.
Future<void> importDocumentFile(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx', 'txt', 'md', 'doc', 'pdf'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    final bytes = f.bytes;
    if (bytes == null) throw ImportException('Impossible de lire ce fichier.');
    final result = await importFile(f.name, bytes);
    final title = f.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final repo = ref.read(documentRepositoryProvider);
    final doc = await repo.create(title: title, category: 'document');
    final kept = await attachImportedImages(ref.read(assetRepositoryProvider), result.model, result.images);
    if (kept > 0) ref.read(assetsRevisionProvider.notifier).state++;
    await repo.saveContent(doc.id, result.model.toJsonString(), snapshot: true);
    ref.read(documentsRevisionProvider.notifier).state++;
    ref.read(workspaceProvider.notifier).openSection(Section.editor, docId: doc.id, title: doc.title);
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(result.warnings.isEmpty ? 'Contrat ouvert : vous pouvez le modifier.' : 'Contrat ouvert. ${result.warnings.join(' ')}'),
    ));
  } on ImportException catch (e) {
    messenger.showSnackBar(SnackBar(duration: const Duration(seconds: 8), content: Text(e.message)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Importation impossible : $e')));
  }
}

void openDocument(WidgetRef ref, DocumentRecord doc) {
  ref
      .read(workspaceProvider.notifier)
      .openSection(Section.editor, docId: doc.id, title: doc.title);
}

/// Bascule liste / colonnes, mémorisée pour toute l'application.
class ViewToggle extends ConsumerWidget {
  const ViewToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.viewMode));
    final st = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    Widget b(ViewMode m, IconData icon, String tip) => Tooltip(
          message: tip,
          child: InkWell(
            onTap: () => st.setViewMode(m),
            borderRadius: BorderRadius.circular(4),
            child: Container(
              width: 28,
              height: 26,
              decoration: BoxDecoration(
                color: mode == m ? scheme.primary : null,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(icon, size: 16, color: mode == m ? scheme.onPrimary : scheme.onSurface),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      b(ViewMode.list, Icons.view_list_outlined, 'Affichage en liste'),
      b(ViewMode.grid, Icons.grid_view, 'Affichage en colonnes'),
    ]);
  }
}

/// Actions communes aux documents (liste et colonnes).
class DocActions {
  DocActions(this.context, this.ref, this.doc);

  final BuildContext context;
  final WidgetRef ref;
  final DocumentRecord doc;

  DocumentRepository get repo => ref.read(documentRepositoryProvider);
  void refresh() => ref.read(documentsRevisionProvider.notifier).state++;

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> rename() async {
    final ctrl = TextEditingController(text: doc.title);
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
      await repo.rename(doc.id, name);
      refresh();
    }
  }

  Future<void> toTrash() async {
    if (await _confirm('Mettre à la corbeille ?',
        '« ${doc.title} » ira dans la corbeille. Vous pourrez le récupérer.', 'Mettre à la corbeille')) {
      await repo.delete(doc.id);
      refresh();
    }
  }

  Future<void> restore() async {
    await repo.restore(doc.id);
    refresh();
  }

  Future<void> purge() async {
    if (await _confirm('Supprimer définitivement ?',
        '« ${doc.title} » sera effacé pour toujours. Cette action est irréversible.', 'Supprimer')) {
      await repo.purge(doc.id);
      refresh();
    }
  }

  Future<void> toggleFavorite() async {
    await repo.setFavorite(doc.id, !doc.favorite);
    refresh();
  }

  Future<void> toggleStatus() async {
    await repo.setStatus(doc.id, doc.isFinal ? kStatusDraft : kStatusDone);
    refresh();
  }

  void handle(String v) {
    switch (v) {
      case 'open':
        openDocument(ref, doc);
      case 'rename':
        rename();
      case 'status':
        toggleStatus();
      case 'delete':
        toTrash();
      case 'restore':
        restore();
      case 'purge':
        purge();
    }
  }

  List<PopupMenuEntry<String>> menu() => doc.inTrash
      ? const [
          PopupMenuItem(value: 'restore', child: Text('Restaurer')),
          PopupMenuItem(value: 'purge', child: Text('Supprimer définitivement')),
        ]
      : [
          const PopupMenuItem(value: 'rename', child: Text('Renommer')),
          PopupMenuItem(
              value: 'status',
              child: Text(doc.isFinal ? 'Remettre en brouillon' : 'Marquer comme finalisé')),
          const PopupMenuItem(value: 'delete', child: Text('Mettre à la corbeille')),
        ];
}

class DocumentTile extends ConsumerWidget {
  const DocumentTile({super.key, required this.doc});

  final DocumentRecord doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = DocActions(context, ref, doc);
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(doc.inTrash ? Icons.delete_outline : Section.documents.icon),
      title: Text(doc.title, overflow: TextOverflow.ellipsis),
      subtitle: Text(doc.inTrash
          ? '${doc.categoryLabel} · supprimé le ${formatDateTime(doc.deletedAt!)}'
          : '${doc.categoryLabel} · ${doc.statusLabel} · ${formatDateTime(doc.updatedAt)}'),
      onTap: doc.inTrash ? null : () => openDocument(ref, doc),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (doc.inTrash)
            IconButton(
              tooltip: 'Restaurer',
              icon: const Icon(Icons.restore_from_trash_outlined),
              onPressed: a.restore,
            )
          else
            IconButton(
              tooltip: doc.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(doc.favorite ? Icons.star : Icons.star_outline,
                  color: doc.favorite ? scheme.secondary : null),
              onPressed: a.toggleFavorite,
            ),
          PopupMenuButton<String>(onSelected: a.handle, itemBuilder: (_) => a.menu()),
        ],
      ),
    );
  }
}

/// Présentation en colonnes : une carte par document.
class DocumentCard extends ConsumerWidget {
  const DocumentCard({super.key, required this.doc});

  final DocumentRecord doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = DocActions(context, ref, doc);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: doc.inTrash ? null : () => openDocument(ref, doc),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(doc.inTrash ? Icons.delete_outline : Section.documents.icon,
                    size: 20, color: scheme.primary),
                const Spacer(),
                if (doc.inTrash)
                  InkWell(
                      onTap: a.restore,
                      child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.restore_from_trash_outlined, size: 18)))
                else
                  InkWell(
                      onTap: a.toggleFavorite,
                      child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(doc.favorite ? Icons.star : Icons.star_outline,
                              size: 18, color: doc.favorite ? scheme.secondary : null))),
                PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    onSelected: a.handle,
                    itemBuilder: (_) => a.menu()),
              ]),
              const SizedBox(height: 6),
              Text(doc.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(doc.categoryLabel,
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
              Text(doc.inTrash ? 'Supprimé ${formatShort(doc.deletedAt!)}' : '${doc.statusLabel} · ${formatShort(doc.updatedAt)}',
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liste ou colonnes selon le réglage global.
class DocumentCollection extends ConsumerWidget {
  const DocumentCollection({super.key, required this.docs});

  final List<DocumentRecord> docs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.viewMode));
    if (mode == ViewMode.grid) {
      return GridView.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 230, mainAxisExtent: 128, crossAxisSpacing: 10, mainAxisSpacing: 10),
        itemCount: docs.length,
        itemBuilder: (_, i) => DocumentCard(doc: docs[i]),
      );
    }
    return AdaptiveList(
      itemCount: docs.length,
      itemHeight: 78,
      gap: 6,
      itemBuilder: (_, i) => Card(margin: EdgeInsets.zero, child: Center(child: DocumentTile(doc: docs[i]))),
    );
  }
}

class DocumentListPage extends ConsumerStatefulWidget {
  const DocumentListPage({
    super.key,
    required this.title,
    this.categories = const [],
    this.favoritesOnly = false,
    this.status = '',
    this.trash = false,
  });

  final String title;
  final List<String> categories;
  final bool favoritesOnly;
  final String status;
  final bool trash;

  @override
  ConsumerState<DocumentListPage> createState() => _DocumentListPageState();
}

class _DocumentListPageState extends ConsumerState<DocumentListPage> {
  String _query = '';

  Future<void> _emptyTrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Vider la corbeille ?'),
        content: const Text('Tous les documents de la corbeille seront effacés définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Vider')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(documentRepositoryProvider).emptyTrash();
    ref.read(documentsRevisionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final filter = docFilter(
      query: _query,
      favorites: widget.favoritesOnly,
      categories: widget.categories.join(','),
      status: widget.status,
      trash: widget.trash,
    );
    final docs = ref.watch(documentsProvider(filter));
    final count = docs.valueOrNull?.length ?? 0;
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
              const ViewToggle(),
              const SizedBox(width: 8),
              if (widget.trash)
                OutlinedButton.icon(
                  onPressed: count == 0 ? null : _emptyTrash,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Vider la corbeille'),
                )
              else if (!widget.favoritesOnly)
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
                  ? Center(
                      child: Text(widget.trash
                          ? 'La corbeille est vide.'
                          : 'Aucun document pour le moment.'))
                  : DocumentCollection(docs: list),
            ),
          ),
        ],
      ),
    );
  }
}
