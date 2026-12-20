import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import '../../engine/model.dart';
import '../../engine/templates.dart';
import '../documents/document_list_page.dart' show ViewToggle, promptNewDocument;
import '../documents/document_repository.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';
import 'new_document_wizard.dart';
import 'template_repository.dart';

/// Crée un document avec un contenu de départ puis l'ouvre dans l'éditeur.
Future<DocumentRecord> createDocumentFrom(WidgetRef ref,
    {required String title, required String category, required String content}) async {
  final repo = ref.read(documentRepositoryProvider);
  final doc = await repo.create(title: title, category: category);
  await repo.saveContent(doc.id, content);
  ref.read(documentsRevisionProvider.notifier).state++;
  ref.read(workspaceProvider.notifier).openSection(Section.editor, docId: doc.id, title: doc.title);
  return doc;
}

class _Entry {
  _Entry(this.id, this.title, this.description, this.category, this.build, {this.user});

  final String id;
  final String title;
  final String description;
  final String category; // clef de kTemplateCategories ou 'mes'
  final String Function() build;
  final UserTemplate? user;
}

/// Catalogue de modèles : modèles prêts à l'emploi et modèles personnels.
class TemplatesPage extends ConsumerStatefulWidget {
  const TemplatesPage({super.key});

  @override
  ConsumerState<TemplatesPage> createState() => _TemplatesPageState();
}

class _TemplatesPageState extends ConsumerState<TemplatesPage> {
  String _cat = 'tous';
  String _query = '';

  Future<void> _use(_Entry e) async {
    final def = templateById(e.id);
    if (e.user == null && def != null) {
      await showNewDocumentWizard(context, ref, def);
      return;
    }
    final ctrl = TextEditingController(text: e.title);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(e.title),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Titre du nouveau document')),
            const SizedBox(height: 10),
            Text(e.user == null ? kTemplateDisclaimer : 'Votre modèle : en-tête, pied de page, éléments et champs sont repris.',
                style: TextStyle(fontSize: 12, color: Theme.of(d).colorScheme.onSurfaceVariant)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Créer le document')),
        ],
      ),
    );
    final title = ctrl.text;
    Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (ok != true) return;
    final cat = e.user?.category ?? 'document';
    await createDocumentFrom(ref,
        title: title,
        category: e.user == null ? documentCategoryFor(templateById(e.id)!) : cat,
        content: e.build());
  }

  Future<void> _delete(UserTemplate u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer ce modèle ?'),
        content: Text('« ${u.name} » sera supprimé. Les documents déjà créés ne changent pas.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(templateRepositoryProvider).delete(u.id);
    ref.read(templatesRevisionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(settingsProvider.select((s) => s.viewMode));
    final mine = ref.watch(userTemplatesProvider).valueOrNull ?? const <UserTemplate>[];
    final entries = <_Entry>[
      for (final u in mine)
        _Entry(u.id, u.name, 'Modèle personnel', 'mes', () => u.content, user: u),
      for (final t in kTemplates)
        _Entry(t.id, t.title, t.description, t.category, () => buildTemplate(t).toJsonString()),
    ];
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final e in entries)
        if ((_cat == 'tous' || e.category == _cat) &&
            (q.isEmpty || e.title.toLowerCase().contains(q) || e.description.toLowerCase().contains(q)))
          e
    ];
    Widget card(_Entry e) => Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _use(e),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(e.user != null ? Icons.bookmark_outline : Icons.description_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                  if (e.user != null)
                    IconButton(
                        tooltip: 'Supprimer',
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _delete(e.user!),
                        icon: const Icon(Icons.delete_outline)),
                ]),
                const SizedBox(height: 4),
                Text(e.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const Spacer(),
                Text(e.category == 'mes' ? 'Mes modèles' : kTemplateCategories[e.category] ?? '',
                    style: TextStyle(fontSize: 11, color: scheme.primary)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Mes modèles', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          const ViewToggle(),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: () => promptNewDocument(context, ref),
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Page vierge')),
        ]),
        const SizedBox(height: 4),
        Text('${kTemplates.length} modèles prêts à l’emploi. $kTemplateDisclaimer',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Rechercher un modèle…', isDense: true),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final e in {'tous': 'Tous', if (mine.isNotEmpty) 'mes': 'Mes modèles', ...kTemplateCategories}.entries)
            ChoiceChip(
                label: Text(e.value, style: const TextStyle(fontSize: 12)),
                selected: _cat == e.key,
                onSelected: (_) => setState(() => _cat = e.key)),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Text('Aucun modèle trouvé.', style: TextStyle(color: scheme.onSurfaceVariant)))
              : mode == ViewMode.grid
                  ? GridView.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 300, mainAxisExtent: 140, crossAxisSpacing: 10, mainAxisSpacing: 10),
                      itemCount: shown.length,
                      itemBuilder: (_, i) => card(shown[i]))
                  : AdaptiveList(
                      itemCount: shown.length,
                      itemHeight: 64,
                      gap: 6,
                      itemBuilder: (_, i) {
                        final e = shown[i];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            dense: true,
                            leading: Icon(e.user != null ? Icons.bookmark_outline : Icons.description_outlined, color: scheme.primary),
                            title: Text(e.title),
                            subtitle: Text('${e.category == 'mes' ? 'Mes modèles' : kTemplateCategories[e.category] ?? ''} — ${e.description}',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: e.user != null
                                ? IconButton(onPressed: () => _delete(e.user!), icon: const Icon(Icons.delete_outline))
                                : null,
                            onTap: () => _use(e),
                          ),
                        );
                      }),
        ),
      ]),
    );
  }
}

/// Enregistre le document ouvert comme modèle personnel.
Future<bool> saveAsTemplate(BuildContext context, WidgetRef ref, DocModel model, {String initialName = ''}) async {
  final ctrl = TextEditingController(text: initialName);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Enregistrer comme modèle'),
      content: SizedBox(
        width: 360,
        child: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nom du modèle')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Enregistrer')),
      ],
    ),
  );
  final name = ctrl.text;
  Future.delayed(const Duration(milliseconds: 500), ctrl.dispose);
  if (ok != true) return false;
  await ref.read(templateRepositoryProvider).add(name: name, category: 'document', content: model.toJsonString());
  ref.read(templatesRevisionProvider.notifier).state++;
  return true;
}
