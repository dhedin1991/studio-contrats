import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../editor/page_preview.dart';
import '../../engine/layout.dart';
import '../../engine/model.dart';
import '../documents/document_list_page.dart';
import '../documents/document_repository.dart';
import '../workspace/workspace_shell.dart';

/// Anneau de progression : proportion d'un total.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.label,
    required this.count,
    required this.color,
  });

  final double value;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 78,
          height: 78,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: CircularProgressIndicator(
                  value: value.clamp(0.0, 1.0),
                  strokeWidth: 8,
                  color: color,
                  backgroundColor: scheme.outlineVariant,
                ),
              ),
              Text('$count', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

class ActivityChart extends StatelessWidget {
  const ActivityChart({super.key, required this.values});

  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = values.fold<int>(1, (a, b) => b > a ? b : a);
    final now = DateTime.now();
    const days = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${values[i]}',
                        style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Container(
                      height: 4 + 56.0 * values[i] / maxV,
                      decoration: BoxDecoration(
                        color: i == values.length - 1 ? scheme.primary : scheme.primary.withAlpha(120),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                        days[now.subtract(Duration(days: values.length - 1 - i)).weekday - 1],
                        style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  String _query = '';

  Widget _panel(String title, Widget child, {double? width}) {
    final scheme = Theme.of(context).colorScheme;
    // Material (et non un simple cadre coloré) : les lignes cliquables affichent leur effet au survol.
    return SizedBox(
      width: width,
      child: Material(
      color: scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
            child: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          Divider(height: 1, color: scheme.outline),
          Padding(padding: const EdgeInsets.all(10), child: child),
        ],
      ),
    ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final stats = ref.watch(statsProvider).valueOrNull;
    final docs = ref.watch(
        documentsProvider(docFilter(query: _query)));
    final activity = ref.watch(activityProvider).valueOrNull ?? const <ActivityEntry>[];

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 700;
      final rings = _panel(
        'Suivi',
        Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceEvenly,
          children: [
            ProgressRing(
                value: stats?.ratio(stats.finalised) ?? 0,
                label: 'Finalisés',
                count: stats?.finalised ?? 0,
                color: scheme.primary),
            ProgressRing(
                value: stats?.ratio(stats.favorites) ?? 0,
                label: 'Favoris',
                count: stats?.favorites ?? 0,
                color: scheme.secondary),
            ProgressRing(
                value: stats?.ratio(stats.active7) ?? 0,
                label: 'Actifs 7 j',
                count: stats?.active7 ?? 0,
                color: scheme.tertiary),
            ProgressRing(
                value: stats?.ratio(stats.contracts) ?? 0,
                label: 'Contrats',
                count: stats?.contracts ?? 0,
                color: scheme.error),
          ],
        ),
      );
      final chart = _panel('Activité des 7 derniers jours',
          ActivityChart(values: stats?.activityPerDay ?? List.filled(7, 0)));

      Widget list(String title, List<DocumentRecord> items, String empty) => _panel(
            title,
            items.isEmpty
                ? Text(empty, style: TextStyle(color: scheme.onSurfaceVariant))
                : Column(children: [for (final d in items) DocumentTile(doc: d)]),
          );

      final results = docs.valueOrNull ?? const <DocumentRecord>[];
      final drafts = results.where((d) => !d.isFinal).take(5).toList();
      final recents = results.take(6).toList();
      final history = _panel(
        'Historique',
        activity.isEmpty
            ? Text('Aucune activité.', style: TextStyle(color: scheme.onSurfaceVariant))
            : Column(children: [for (final a in activity.take(8)) ActivityRow(entry: a)]),
      );

      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un document',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => promptNewDocument(context, ref),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Nouveau'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (searching)
            list('Résultats', results, 'Aucun résultat.')
          else ...[
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: rings),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: chart),
              ])
            else ...[
              rings,
              const SizedBox(height: 12),
              chart,
            ],
            const SizedBox(height: 12),
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: list('Travaux en cours', drafts, 'Aucun brouillon.')),
                const SizedBox(width: 12),
                Expanded(child: history),
              ])
            else ...[
              list('Travaux en cours', drafts, 'Aucun brouillon.'),
              const SizedBox(height: 12),
              history,
            ],
            const SizedBox(height: 12),
            list('Documents récents', recents, 'Aucun document pour le moment.'),
            const SizedBox(height: 12),
            if (recents.isNotEmpty) _LastDocPreview(doc: recents.first),
          ],
        ],
      );
    });
  }
}

/// Aperçu réel (page 1) du dernier document modifié.
class _LastDocPreview extends ConsumerWidget {
  const _LastDocPreview({required this.doc});

  final DocumentRecord doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<String?>(
      future: ref.read(documentRepositoryProvider).loadContent(doc.id),
      builder: (context, snap) {
        if (!snap.hasData && snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final layout = paginate(DocModel.fromJsonString(snap.data));
        const scale = 0.32;
        final s = layout.setup;
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            border: Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => openDocument(ref, doc),
                child: Container(
                  color: Colors.white,
                  width: s.pageWidth * scale,
                  height: s.pageHeight * scale,
                  child: CustomPaint(
                    painter: PagePainter(
                      items: layout.pages.first,
                      setup: s,
                      pageIndex: 0,
                      pageCount: layout.pageCount,
                      scale: scale,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Dernier document',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(doc.title, style: const TextStyle(fontSize: 14)),
                    Text('${layout.pageCount} page${layout.pageCount > 1 ? 's' : ''} · ${doc.statusLabel}',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    OutlinedButton(
                        onPressed: () => openDocument(ref, doc), child: const Text('Ouvrir')),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
