import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../documents/document_list_page.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final docs = ref.watch(
        documentsProvider((query: _query, favorites: false, categories: '')));
    final shortcuts = Section.values
        .where((s) => s.inNav && s != Section.dashboard && s != Section.documents)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Tableau de bord',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
            FilledButton.icon(
              onPressed: () => promptNewDocument(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nouveau document'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            hintText: 'Rechercher un document',
            prefixIcon: Icon(Icons.search, size: 20),
          ),
        ),
        const SizedBox(height: 18),
        if (!searching) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final s in shortcuts)
                SizedBox(
                  width: 170,
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => ref.read(workspaceProvider.notifier).openSection(s),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(s.icon, color: scheme.primary, size: 22),
                            const SizedBox(height: 10),
                            Text(s.label,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
        ],
        Text(searching ? 'Résultats' : 'Documents récents',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        docs.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('Erreur : $e'),
          data: (list) {
            final shown = searching ? list : list.take(6).toList();
            if (shown.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Aucun document pour le moment.'),
              );
            }
            return Card(
              child: Column(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const Divider(),
                    DocumentTile(doc: shown[i]),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
