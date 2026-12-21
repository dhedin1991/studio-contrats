import 'dart:convert';

import '../../core/db/app_database.dart';
import '../../engine/billing.dart';

/// Mes coordonnées (émetteur), mes comptes bancaires et la numérotation, conservés sur l'appareil.
class BillingProfile {
  BillingProfile({BillParty? issuer, List<BankAccount>? banks, this.currency = 'EUR', this.vat = 20, this.withVat = true, this.logoAssetId})
      : issuer = issuer ?? BillParty(),
        banks = banks ?? [];

  BillParty issuer;
  List<BankAccount> banks;
  String currency;
  double vat;
  bool withVat;
  String? logoAssetId;

  Map<String, Object?> toJson() => {
        'issuer': issuer.toJson(),
        'banks': [for (final b in banks) b.toJson()],
        'currency': currency,
        'vat': vat,
        'withVat': withVat,
        'logo': logoAssetId,
      };

  factory BillingProfile.fromJson(Map<String, Object?> m) => BillingProfile(
        issuer: m['issuer'] is Map ? BillParty.fromJson((m['issuer'] as Map).cast<String, Object?>()) : null,
        banks: [for (final b in (m['banks'] as List? ?? const [])) BankAccount.fromJson((b as Map).cast<String, Object?>())],
        currency: (m['currency'] as String?) ?? 'EUR',
        vat: ((m['vat'] as num?) ?? 20).toDouble(),
        withVat: m['withVat'] != false,
        logoAssetId: m['logo'] as String?,
      );
}

class BillingStore {
  BillingStore(this.db);
  final AppDatabase db;

  static const _key = 'billing.profile';

  Future<BillingProfile> load() async {
    try {
      final s = await db.getSetting(_key);
      if (s == null || s.isEmpty) return BillingProfile();
      return BillingProfile.fromJson((jsonDecode(s) as Map).cast<String, Object?>());
    } catch (_) {
      return BillingProfile();
    }
  }

  Future<void> save(BillingProfile p) => db.setSetting(_key, jsonEncode(p.toJson()));

  /// Prochain numéro de la série (ex. FAC-2026-003), sans l'enregistrer.
  Future<String> nextNumber(String prefix, {DateTime? now}) async {
    final year = (now ?? DateTime.now()).year;
    final n = int.tryParse(await db.getSetting('billing.counter.$prefix.$year') ?? '') ?? 0;
    return '$prefix-$year-${(n + 1).toString().padLeft(3, '0')}';
  }

  /// Marque ce numéro comme utilisé (si c'est le suivant de la série).
  Future<void> consumeNumber(String prefix, String number, {DateTime? now}) async {
    final year = (now ?? DateTime.now()).year;
    final m = RegExp('^$prefix-$year-(\\d+)\$').firstMatch(number);
    if (m == null) return;
    final used = int.parse(m.group(1)!);
    final cur = int.tryParse(await db.getSetting('billing.counter.$prefix.$year') ?? '') ?? 0;
    if (used > cur) await db.setSetting('billing.counter.$prefix.$year', used.toString());
  }
}
