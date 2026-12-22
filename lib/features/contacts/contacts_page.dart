import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import 'contact_repository.dart';

final contactsProvider = FutureProvider.autoDispose<List<Contact>>((ref) {
  ref.watch(contactsRevisionProvider);
  return ref.watch(contactRepositoryProvider).list();
});

/// Carnet de clients, partenaires et fournisseurs.
class ContactsPage extends ConsumerStatefulWidget {
  const ContactsPage({super.key});

  @override
  ConsumerState<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends ConsumerState<ContactsPage> {
  String _query = '';
  String? _kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final async = ref.watch(contactsProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editContact(context, ref, null),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Nouveau contact'),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Rechercher un nom, une entreprise, un e-mail…', isDense: true),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text('Tous'), selected: _kind == null, onSelected: (_) => setState(() => _kind = null)),
            for (final e in kContactKinds.entries)
              ChoiceChip(label: Text(e.value), selected: _kind == e.key, onSelected: (_) => setState(() => _kind = e.key)),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Erreur : $e')),
              data: (all) {
                final q = _query.trim().toLowerCase();
                final list = all.where((c) {
                  if (_kind != null && c.kind != _kind) return false;
                  if (q.isEmpty) return true;
                  return [c.name, c.company, c.address, c.phone, c.email, c.identification, c.notes].any((s) => s.toLowerCase().contains(q));
                }).toList();
                if (list.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        all.isEmpty
                            ? 'Aucun contact pour le moment.\nEnregistrez vos clients et partenaires une seule fois : leurs coordonnées se rempliront ensuite toutes seules dans vos contrats et vos factures.'
                            : 'Aucun résultat.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }
                return AdaptiveList(
                  itemCount: list.length,
                  itemHeight: 76,
                  padding: const EdgeInsets.only(bottom: 88),
                  itemBuilder: (_, i) => _tile(list[i], scheme),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tile(Contact c, ColorScheme scheme) {
    final initials = c.displayName.isEmpty ? '?' : c.displayName.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => editContact(context, ref, c),
        leading: CircleAvatar(backgroundColor: scheme.primaryContainer, foregroundColor: scheme.onPrimaryContainer, child: Text(initials)),
        title: Text(c.displayName.isEmpty ? 'Sans nom' : c.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text([kContactKinds[c.kind] ?? c.kind, if (c.subtitle.isNotEmpty) c.subtitle].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: 'Supprimer',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _confirmDelete(c),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Contact c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer ce contact ?'),
        content: Text('« ${c.displayName} » sera supprimé du carnet. Vos documents ne sont pas modifiés.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(contactRepositoryProvider).delete(c.id);
      ref.read(contactsRevisionProvider.notifier).state++;
    }
  }
}

/// Fiche de création ou de modification. Retourne le contact enregistré.
Future<Contact?> editContact(BuildContext context, WidgetRef ref, Contact? existing, {String kind = 'client'}) async {
  final repo = ref.read(contactRepositoryProvider);
  final c = existing ?? repo.blank(kind: kind);
  final name = TextEditingController(text: c.name);
  final company = TextEditingController(text: c.company);
  final address = TextEditingController(text: c.address);
  final phone = TextEditingController(text: c.phone);
  final email = TextEditingController(text: c.email);
  final ident = TextEditingController(text: c.identification);
  final bank = TextEditingController(text: c.bank);
  final iban = TextEditingController(text: c.iban);
  final bic = TextEditingController(text: c.bic);
  final notes = TextEditingController(text: c.notes);
  var k = c.kind;
  final saved = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: Text(existing == null ? 'Nouveau contact' : 'Modifier le contact'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, children: [
                for (final e in kContactKinds.entries) ChoiceChip(label: Text(e.value), selected: k == e.key, onSelected: (_) => set(() => k = e.key)),
              ]),
              const SizedBox(height: 12),
              TwoColumns(breakpoint: 560, children: [
                Column(children: [
                  LabeledField(label: 'Nom et prénom', controller: name, icon: Icons.person_outline),
                  LabeledField(label: 'Entreprise ou organisation', controller: company, icon: Icons.business_outlined),
                  LabeledField(label: 'Adresse', controller: address, icon: Icons.place_outlined, multi: true),
                  LabeledField(label: 'Téléphone', controller: phone, icon: Icons.phone_outlined, keyboard: TextInputType.phone),
                  LabeledField(label: 'E-mail', controller: email, icon: Icons.mail_outline, keyboard: TextInputType.emailAddress),
                ]),
                Column(children: [
                  LabeledField(label: 'Identification (SIRET, n° de TVA…)', controller: ident, icon: Icons.badge_outlined),
                  LabeledField(label: 'Banque', controller: bank, icon: Icons.account_balance_outlined),
                  LabeledField(label: 'IBAN', controller: iban, icon: Icons.credit_card_outlined),
                  LabeledField(label: 'BIC / SWIFT', controller: bic, icon: Icons.numbers),
                  LabeledField(label: 'Notes', controller: notes, icon: Icons.notes_outlined, multi: true),
                ]),
              ]),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Enregistrer')),
        ],
      ),
    ),
  );
  Contact? result;
  if (saved == true && (name.text.trim().isNotEmpty || company.text.trim().isNotEmpty)) {
    c
      ..kind = k
      ..name = name.text.trim()
      ..company = company.text.trim()
      ..address = address.text.trim()
      ..phone = phone.text.trim()
      ..email = email.text.trim()
      ..identification = ident.text.trim()
      ..bank = bank.text.trim()
      ..iban = iban.text.trim()
      ..bic = bic.text.trim()
      ..notes = notes.text.trim();
    result = await repo.save(c);
    ref.read(contactsRevisionProvider.notifier).state++;
  }
  for (final x in [name, company, address, phone, email, ident, bank, iban, bic, notes]) {
    Future.delayed(const Duration(milliseconds: 500), x.dispose);
  }
  return result;
}

/// Fenêtre de choix d'un contact existant (avec recherche et création rapide).
Future<Contact?> pickContact(BuildContext context, WidgetRef ref, {String title = 'Choisir un contact'}) {
  return showDialog<Contact>(
    context: context,
    builder: (d) => _ContactPicker(title: title),
  );
}

class _ContactPicker extends ConsumerStatefulWidget {
  const _ContactPicker({required this.title});
  final String title;

  @override
  ConsumerState<_ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends ConsumerState<_ContactPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contactsProvider);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(children: [
          TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Rechercher', isDense: true), onChanged: (v) => setState(() => _q = v.toLowerCase())),
          const SizedBox(height: 8),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Erreur : $e'),
              data: (all) {
                final list = all.where((c) => _q.isEmpty || '${c.displayName} ${c.name} ${c.email}'.toLowerCase().contains(_q)).toList();
                if (list.isEmpty) {
                  return const Center(child: Text('Aucun contact. Créez-en un avec « Nouveau ».', textAlign: TextAlign.center));
                }
                return ListView(children: [
                  for (final c in list)
                    ListTile(
                      dense: true,
                      title: Text(c.displayName),
                      subtitle: Text([kContactKinds[c.kind] ?? c.kind, if (c.subtitle.isNotEmpty) c.subtitle].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.of(context).pop(c),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        OutlinedButton.icon(
          onPressed: () async {
            final c = await editContact(context, ref, null);
            if (c != null && context.mounted) Navigator.of(context).pop(c);
          },
          icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
          label: const Text('Nouveau'),
        ),
      ],
    );
  }
}
