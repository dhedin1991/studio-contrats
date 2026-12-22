import 'templates.dart';

/// Libellé, groupe et indice de saisie d'un champ automatique, pour le formulaire guidé.
class FieldInfo {
  const FieldInfo(this.key, this.label, this.group, {this.hint = '', this.multiline = false, this.number = false});

  final String key;
  final String label;
  final String group;
  final String hint;
  final bool multiline;
  final bool number;
}

const kFieldGroups = ['Les parties', 'Lieu et date', 'Montants', 'Durée et échéances', 'Autres informations'];

const _known = <String, (String, String, String)>{
  'date': ('Date de signature', 'Lieu et date', 'JJ/MM/AAAA'),
  'lieu': ('Lieu de signature', 'Lieu et date', 'Ville'),
  'numero_contrat': ('Numéro du contrat', 'Lieu et date', 'Ex. : 2026-001'),
  'reference': ('Référence', 'Lieu et date', ''),
  'montant': ('Montant', 'Montants', 'Ex. : 5 000 €'),
  'montant_en_lettres': ('Montant en toutes lettres', 'Montants', 'Écrit automatiquement à partir du montant'),
  'montant_echeance': ('Montant de chaque échéance', 'Montants', ''),
  'taux_interet': ('Taux d’intérêt annuel (%)', 'Montants', 'Ex. : 8'),
  'nombre_echeances': ('Nombre d’échéances', 'Durée et échéances', ''),
  'duree': ('Durée', 'Durée et échéances', 'Ex. : 12 mois'),
  'date_debut': ('Date de début', 'Durée et échéances', 'JJ/MM/AAAA'),
  'date_echeance': ('Date d’échéance', 'Durée et échéances', 'JJ/MM/AAAA'),
  'date_fin': ('Date de fin', 'Durée et échéances', 'JJ/MM/AAAA'),
  'pays': ('Pays (droit applicable)', 'Autres informations', 'Ex. : France'),
  'objet': ('Objet', 'Autres informations', ''),
  'nom_client': ('Nom du destinataire', 'Les parties', ''),
  'entreprise': ('Nom de l’entreprise', 'Les parties', ''),
  'adresse': ('Adresse', 'Les parties', ''),
  'telephone': ('Téléphone', 'Les parties', ''),
  'email': ('E-mail', 'Les parties', ''),
  'signataire': ('Nom du signataire', 'Les parties', ''),
  'fonction_signataire': ('Fonction du signataire', 'Les parties', ''),
};

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _roleName(String r) => _cap(r.replaceFirst(RegExp(r"^(le |la |l’|l')"), ''));

/// Informations d'affichage d'un champ ; [roles] = libellés des parties du modèle.
FieldInfo fieldInfo(String key, [List<String> roles = const []]) {
  final m = RegExp(r'^(partie|adresse_partie|id_partie|contact_partie)_(\d+)$').firstMatch(key);
  if (m != null) {
    final i = int.parse(m.group(2)!) - 1;
    final role = i < roles.length ? _roleName(roles[i]) : 'Partie ${i + 1}';
    final (label, hint) = switch (m.group(1)!) {
      'partie' => ('$role — nom complet ou raison sociale', ''),
      'adresse_partie' => ('$role — adresse', 'Rue, ville, pays'),
      'id_partie' => ('$role — identification', 'SIRET, n° de TVA, pièce d’identité…'),
      _ => ('$role — téléphone ou e-mail', ''),
    };
    return FieldInfo(key, label, 'Les parties', hint: hint);
  }
  final k = _known[key];
  if (k != null) return FieldInfo(key, k.$1, k.$2, hint: k.$3, number: key == 'taux_interet' || key == 'nombre_echeances');
  final label = _cap(key.replaceAll('_', ' '));
  final group = key.startsWith('date') ? 'Durée et échéances' : 'Autres informations';
  return FieldInfo(key, label, group, multiline: key.length > 12);
}

/// Champs d'un modèle regroupés dans l'ordre d'affichage.
Map<String, List<FieldInfo>> groupFields(Iterable<String> keys, [List<String> roles = const []]) {
  final out = {for (final g in kFieldGroups) g: <FieldInfo>[]};
  for (final k in keys) {
    final fi = fieldInfo(k, roles);
    out[fi.group]!.add(fi);
  }
  out.removeWhere((_, v) => v.isEmpty);
  return out;
}

List<String> rolesOf(String templateId) => templateById(templateId)?.roles ?? const [];
