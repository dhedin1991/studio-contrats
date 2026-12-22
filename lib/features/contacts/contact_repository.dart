import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/ids.dart';
import '../../sync/tombstones.dart';

const kContactKinds = {'client': 'Client', 'partenaire': 'Partenaire', 'fournisseur': 'Fournisseur'};

class Contact {
  Contact({
    required this.id,
    this.name = '',
    this.kind = 'client',
    this.company = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.identification = '',
    this.bank = '',
    this.iban = '',
    this.bic = '',
    this.notes = '',
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name, kind, company, address, phone, email, identification, bank, iban, bic, notes;
  DateTime updatedAt;

  /// Nom affiché : l'entreprise si elle existe, sinon la personne.
  String get displayName => company.trim().isNotEmpty ? company.trim() : name.trim();

  String get subtitle => [if (company.trim().isNotEmpty && name.trim().isNotEmpty) name.trim(), if (email.isNotEmpty) email, if (phone.isNotEmpty) phone].join(' · ');

  Map<String, Object?> toJson() => {
        'name': name,
        'company': company,
        'address': address,
        'phone': phone,
        'email': email,
        'identification': identification,
        'bank': bank,
        'iban': iban,
        'bic': bic,
        'notes': notes,
      };

  static Contact fromRow(Map<String, Object?> r) {
    final j = jsonDecode(r['json'] as String) as Map<String, dynamic>;
    String s(String k) => (j[k] as String?) ?? '';
    return Contact(
        id: r['id'] as String,
        name: s('name'),
        kind: (r['kind'] as String?) ?? 'client',
        company: s('company'),
        address: s('address'),
        phone: s('phone'),
        email: s('email'),
        identification: s('identification'),
        bank: s('bank'),
        iban: s('iban'),
        bic: s('bic'),
        notes: s('notes'),
        updatedAt: DateTime.fromMillisecondsSinceEpoch((r['updated_at'] as num).toInt()));
  }
}

/// Carnet de clients, partenaires et fournisseurs.
class ContactRepository {
  ContactRepository(this._db);
  final Database _db;

  Future<List<Contact>> list({String query = '', String? kind}) async {
    final rows = await _db.query('contacts', where: kind == null ? null : 'kind = ?', whereArgs: kind == null ? null : [kind], orderBy: 'name COLLATE NOCASE');
    final q = query.trim().toLowerCase();
    final all = rows.map(Contact.fromRow).toList();
    if (q.isEmpty) return all;
    return all.where((c) => [c.name, c.company, c.address, c.phone, c.email, c.identification, c.notes].any((s) => s.toLowerCase().contains(q))).toList();
  }

  /// Crée (id vide) ou met à jour un contact.
  Future<Contact> save(Contact c) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final label = c.displayName.isEmpty ? 'Sans nom' : c.displayName;
    final exists = (await _db.query('contacts', columns: ['id'], where: 'id = ?', whereArgs: [c.id])).isNotEmpty;
    if (exists) {
      await _db.update('contacts', {'name': label, 'kind': c.kind, 'json': jsonEncode(c.toJson()), 'updated_at': now}, where: 'id = ?', whereArgs: [c.id]);
    } else {
      await _db.insert('contacts', {'id': c.id, 'name': label, 'kind': c.kind, 'json': jsonEncode(c.toJson()), 'created_at': now, 'updated_at': now});
    }
    c.updatedAt = DateTime.fromMillisecondsSinceEpoch(now);
    return c;
  }

  Contact blank({String kind = 'client'}) => Contact(id: newId(), kind: kind);

  Future<void> delete(String id) => _db.transaction((txn) async {
        await txn.delete('contacts', where: 'id = ?', whereArgs: [id]);
        await recordTombstone(txn, 'contact', id);
      });
}
