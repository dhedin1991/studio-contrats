import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import '../../export/export_service.dart';
import '../documents/document_list_page.dart' show openDocument;
import '../documents/document_repository.dart';

/// Une ligne du registre : un document qui porte un numéro de contrat.
class RegisterEntry {
  RegisterEntry(this.doc, this.number, this.parties, this.amount, this.date);
  final DocumentRecord doc;
  final String number, parties, amount, date;
}

/// Lit le numéro, les parties, le montant et la date dans les champs automatiques du document.
RegisterEntry? registerEntryFor(DocumentRecord doc, String content) {
  Map<String, dynamic> fields;
  try {
    final j = jsonDecode(content);
    fields = ((j is Map ? j['fields'] : null) as Map?)?.cast<String, dynamic>() ?? const {};
  } catch (_) {
    return null;
  }
  String s(String k) => ((fields[k] as String?) ?? '').trim();
  final number = s('numero_contrat');
  if (number.isEmpty) return null;
  final parties = [s('partie_1'), s('partie_2'), if (s('partie_1').isEmpty && s('partie_2').isEmpty) s('nom_client')].where((e) => e.isNotEmpty).join(' / ');
  return RegisterEntry(doc, number, parties, s('montant'), s('date'));
}

String registerCsv(List<RegisterEntry> rows) {
  String q(String v) => '"${v.replaceAll('"', '""')}"';
  final b = StringBuffer('Numéro;Document;Type;Parties;Montant;Date;Statut;Dernière modification\n');
  for (final e in rows) {
    final m = e.doc.updatedAt;
    b.writeln([
      e.number,
      e.doc.title,
      e.doc.categoryLabel,
      e.parties,
      e.amount,
      e.date,
      e.doc.statusLabel,
      '${m.day.toString().padLeft(2, '0')}/${m.month.toString().padLeft(2, '0')}/${m.year}'
    ].map(q).join(';'));
  }
  return b.toString();
}

final registerProvider = FutureProvider.autoDispose<List<RegisterEntry>>((ref) async {
  ref.watch(documentsRevisionProvider);
  final repo = ref.watch(documentRepositoryProvider);
  final docs = await repo.list();
  final out = <RegisterEntry>[];
  for (final d in docs) {
    final c = await repo.loadContent(d.id);
    if (c == null) continue;
    final e = registerEntryFor(d, c);
    if (e != null) out.add(e);
  }
  out.sort((a, b) => b.number.compareTo(a.number));
  return out;
});

/// Registre des contrats : tous les documents numérotés, avec leurs parties et leur montant.
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final async = ref.watch(registerProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Rechercher un numéro, une partie, un montant…', isDense: true),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: async.valueOrNull == null || async.value!.isEmpty ? null : () => _export(async.value!),
            icon: const Icon(Icons.table_view_outlined, size: 18),
            label: const Text('Exporter (Excel)'),
          ),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur : $e')),
            data: (all) {
              final list = all.where((e) => _q.isEmpty || '${e.number} ${e.doc.title} ${e.parties} ${e.amount}'.toLowerCase().contains(_q)).toList();
              if (list.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      all.isEmpty
                          ? 'Le registre est vide.\nLes contrats créés avec l’assistant reçoivent un numéro (CT-2027-001…) et apparaissent ici automatiquement.'
                          : 'Aucun résultat.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                );
              }
              return AdaptiveList(
                itemCount: list.length,
                itemHeight: 84,
                padding: const EdgeInsets.only(bottom: 24),
                itemBuilder: (_, i) {
                  final e = list[i];
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      onTap: () => openDocument(ref, e.doc),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(8)),
                        child: Text(e.number, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer)),
                      ),
                      title: Text(e.doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [if (e.parties.isNotEmpty) e.parties, if (e.amount.isNotEmpty) e.amount, if (e.date.isNotEmpty) e.date, e.doc.statusLabel].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _export(List<RegisterEntry> rows) async {
    // BOM + points-virgules : s'ouvre directement et correctement dans Excel en français.
    final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(registerCsv(rows))]);
    final path = await saveExportFile(bytes, 'Registre des contrats.csv');
    if (!mounted || path == null) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registre enregistré.')));
  }
}
