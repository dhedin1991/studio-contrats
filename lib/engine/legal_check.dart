import 'billing.dart';
import 'model.dart';
import 'quality.dart';
import 'templates.dart' show kDraftNoteMarker;

DateTime? _date(String s) {
  final m = RegExp(r'^\s*(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})\s*$').firstMatch(s);
  if (m == null) return null;
  final d = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), y = int.parse(m.group(3)!);
  final dt = DateTime(y, mo, d);
  return dt.month == mo && dt.day == d ? dt : null;
}

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s\u00A0\u202F\-]+'), ' ').trim();

/// Contrôle de cohérence avant exportation : relève des incohérences évidentes entre les informations
/// saisies. Ce n'est pas un avis juridique et le document n'est jamais modifié.
List<QcIssue> checkConsistency(DocModel model, {bool hasSignature = false}) {
  final out = <QcIssue>[];
  String f(String k) => (model.fields[k] ?? '').trim();

  // Montant en chiffres et en lettres
  final montant = f('montant'), lettres = f('montant_en_lettres');
  if (montant.isNotEmpty && lettres.isNotEmpty) {
    final attendu = montantEnLettres(montant);
    if (attendu != null && _norm(attendu) != _norm(lettres)) {
      out.add(const QcIssue(QcLevel.warning, 'Montant différent en chiffres et en lettres',
          'Le montant en chiffres et le montant en lettres ne correspondent pas. En cas de désaccord, le montant en lettres prévaut le plus souvent : vérifiez les deux.'));
    }
  } else if (montant.isNotEmpty && montantEnLettres(montant) == null) {
    out.add(const QcIssue(QcLevel.warning, 'Montant illisible', 'Le champ « montant » ne contient pas de somme exploitable.'));
  }

  // Dates cohérentes
  final debut = _date(f('date_debut'));
  for (final k in ['date_fin', 'date_echeance']) {
    final fin = _date(f(k));
    if (debut != null && fin != null && fin.isBefore(debut)) {
      out.add(QcIssue(QcLevel.warning, 'Dates incohérentes',
          'La date « ${k == 'date_fin' ? 'de fin' : 'd’échéance'} » (${f(k)}) est antérieure à la date de début (${f('date_debut')}).'));
    }
  }
  for (final k in model.fields.keys.where((k) => k.startsWith('date') && f(k).isNotEmpty)) {
    if (RegExp(r'\d').hasMatch(f(k)) && _date(f(k)) == null && RegExp(r'^[\d/.\- ]+$').hasMatch(f(k))) {
      out.add(QcIssue(QcLevel.warning, 'Date invalide', 'La date « ${f(k)} » n’existe pas. Format attendu : JJ/MM/AAAA.'));
    }
  }

  // Note de base de rédaction encore présente
  final note = model.blocks.whereType<Paragraph>().any((p) => p.text.startsWith(kDraftNoteMarker));
  if (note) {
    out.add(const QcIssue(QcLevel.warning, 'Note « à supprimer » encore présente',
        'Le contrat contient toujours la note indiquant qu’il s’agit d’une base de rédaction non validée. Faites-le relire par un professionnel du droit, puis supprimez la note avant l’envoi.'));
  }

  // Parties
  final p1 = _norm(f('partie_1')), p2 = _norm(f('partie_2'));
  if (p1.isNotEmpty && p1 == p2) {
    out.add(const QcIssue(QcLevel.warning, 'Parties identiques', 'Les deux parties portent le même nom. Vérifiez qui est partie 1 et partie 2.'));
  }

  // Taux d'intérêt
  final taux = f('taux_interet');
  if (taux.isNotEmpty) {
    final v = double.tryParse(taux.replaceAll(',', '.').replaceAll('%', '').trim());
    if (v == null) {
      out.add(const QcIssue(QcLevel.warning, 'Taux illisible', 'Le taux d’intérêt n’est pas un nombre.'));
    } else if (v < 0 || v > 40) {
      out.add(QcIssue(QcLevel.warning, 'Taux inhabituel',
          'Le taux d’intérêt de $taux % est ${v < 0 ? 'négatif' : 'très élevé'}. Beaucoup de pays plafonnent les taux (taux d’usure) : vérifiez la règle applicable.'));
    }
  }

  // Texte laissé à compléter
  var restes = 0;
  for (final b in model.blocks) {
    if (b is Paragraph && RegExp(r'\.{4,}|…{2,}|_{4,}|\[[^\]]*(compl|à remplir)[^\]]*\]|\bXXX+\b', caseSensitive: false).hasMatch(b.text)) restes++;
  }
  if (restes > 0) {
    out.add(QcIssue(QcLevel.warning, 'Passages à compléter', '$restes paragraphe(s) contiennent encore des points de suspension, des tirets bas ou « XXX » : ils semblent à compléter.'));
  }

  // Signature d'un contrat
  if (f('partie_1').isNotEmpty && !hasSignature) {
    out.add(const QcIssue(QcLevel.info, 'Aucune signature insérée',
        'Le contrat n’a pas de signature visuelle. Ce n’est pas obligatoire pour l’exportation si vous le faites signer à la main après impression.'));
  }
  return out;
}
