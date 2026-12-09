import 'model.dart';

/// Assistant de rédaction HORS LIGNE : règles de vérification et de présentation.
/// Il propose, l'utilisateur accepte ou refuse chaque suggestion ; rien n'est modifié sans son accord.
/// (La correction orthographique complète ou la rédaction par IA nécessitent Internet ou un service payant :
/// elles ne sont pas incluses ici.)

enum SuggestionKind { missing, format, structure }

class Suggestion {
  Suggestion(this.id, this.kind, this.message, {this.blockId, this.fix, this.fixLabel});

  final String id;
  final SuggestionKind kind;
  final String message;
  final String? blockId;

  /// Applique la correction sur le modèle (null = simple information).
  final void Function(DocModel)? fix;
  final String? fixLabel;
}

String _pText(Paragraph p) => p.text;

void _setText(Paragraph p, String Function(String) f) {
  // Applique f sur le texte complet en conservant le style du premier segment.
  final st = p.runs.isEmpty ? const CharStyle() : p.runs.first.style;
  final old = p.text;
  final neu = f(old);
  if (neu == old) return;
  if (p.runs.length <= 1) {
    p.runs = [TextRun(neu, st)];
    return;
  }
  // Plusieurs styles : on ne remplace que dans chaque segment (corrections locales).
  p.runs = [for (final r in p.runs) TextRun(f(r.text), r.style)];
}

final _doubleSpace = RegExp(r' {2,}');
final _spaceBeforePunct = RegExp(r'([\p{L}\p{N}])([?!;])(?=\s|$)', unicode: true);

List<Suggestion> analyze(DocModel doc) {
  final out = <Suggestion>[];

  // 1. Champs non renseignés
  final missing = [for (final k in doc.fieldKeys) if ((doc.fields[k] ?? '').trim().isEmpty) k];
  if (missing.isNotEmpty) {
    out.add(Suggestion('fields', SuggestionKind.missing,
        '${missing.length} information${missing.length > 1 ? 's' : ''} à renseigner : ${missing.take(8).map((k) => '{{$k}}').join(', ')}${missing.length > 8 ? '…' : ''}. Ouvrez « Champs » pour les remplir une seule fois.'));
  }

  final paras = [for (final b in doc.blocks) if (b is Paragraph) b];
  var emptyRun = 0;
  final emptyToRemove = <String>[];
  for (final p in paras) {
    final t = _pText(p);
    if (t.trim().isEmpty) {
      emptyRun++;
      if (emptyRun >= 2) emptyToRemove.add(p.id);
      continue;
    }
    emptyRun = 0;
    if (_doubleSpace.hasMatch(t)) {
      out.add(Suggestion('dbl-${p.id}', SuggestionKind.format,
          'Espaces en double : « ${_excerpt(t)} »',
          blockId: p.id,
          fixLabel: 'Supprimer les espaces en double',
          fix: (m) => _fixPara(m, p.id, (s) => s.replaceAll(_doubleSpace, ' '))));
    }
    if (_spaceBeforePunct.hasMatch(t)) {
      out.add(Suggestion('pun-${p.id}', SuggestionKind.format,
          'Espace manquant avant ? ! ; (typographie française) : « ${_excerpt(t)} »',
          blockId: p.id,
          fixLabel: 'Ajouter l’espace',
          fix: (m) => _fixPara(m, p.id, (s) => s.replaceAllMapped(_spaceBeforePunct, (x) => '${x[1]} ${x[2]}'))));
    }
    final first = t.trimLeft();
    if (p.list == ListKind.none && first.length > 12 && RegExp(r'^\p{Ll}', unicode: true).hasMatch(first) && !first.startsWith('http')) {
      out.add(Suggestion('cap-${p.id}', SuggestionKind.format,
          'Le paragraphe commence par une minuscule : « ${_excerpt(t)} »',
          blockId: p.id,
          fixLabel: 'Mettre une majuscule',
          fix: (m) => _fixPara(m, p.id, (s) {
                final i = s.length - s.trimLeft().length;
                return s.substring(0, i) + s[i].toUpperCase() + s.substring(i + 1);
              })));
    }
    if (p.preset == ParaPreset.normal &&
        p.list == ListKind.none &&
        t.trim().length > 80 &&
        !RegExp(r'[.!?:;»)]$').hasMatch(t.trim()) &&
        !t.contains('{{')) {
      out.add(Suggestion('end-${p.id}', SuggestionKind.format,
          'Phrase sans ponctuation finale : « ${_excerpt(t)} »',
          blockId: p.id,
          fixLabel: 'Ajouter un point',
          fix: (m) => _fixPara(m, p.id, (s) => '${s.trimRight()}.')));
    }
  }
  if (emptyToRemove.isNotEmpty) {
    out.add(Suggestion('empty', SuggestionKind.format,
        '${emptyToRemove.length} paragraphe${emptyToRemove.length > 1 ? 's' : ''} vide${emptyToRemove.length > 1 ? 's' : ''} en trop (lignes vides successives).',
        fixLabel: 'Supprimer les lignes vides en trop',
        fix: (m) => m.blocks.removeWhere((b) => emptyToRemove.contains(b.id))));
  }

  final all = doc.plainText.toLowerCase();
  final words = RegExp(r'\S+').allMatches(doc.plainText).length;
  final hasHeading = paras.any((p) => p.preset != ParaPreset.normal);
  if (words > 250 && !hasHeading) {
    out.add(Suggestion('struct', SuggestionKind.structure,
        'Le document est long ($words mots) et n’a aucun titre : découpez-le en articles ou en parties (« Titre 1 », « Titre 2 » dans la barre de mise en forme).'));
  }
  final looksContract = all.contains('article') || all.contains('contrat') || all.contains('convention');
  if (looksContract && !all.contains('fait à') && !all.contains('fait a')) {
    out.add(Suggestion('closing', SuggestionKind.missing,
        'Il manque la mention du lieu et de la date de signature (« Fait à …, le … »).',
        fixLabel: 'Ajouter « Fait à {{lieu}}, le {{date}}. » à la fin',
        fix: (m) {
          m.blocks.add(Paragraph(runs: [const TextRun('Fait à {{lieu}}, le {{date}}.', CharStyle())]));
        }));
  }
  if (looksContract && doc.elements.isEmpty && !all.contains('signature') && !all.contains('lu et approuvé')) {
    out.add(Suggestion('sign', SuggestionKind.missing,
        'Aucune signature ni zone de signature n’est prévue. Utilisez Calques ▸ Signatures, ou ajoutez des lignes de signature.'));
  }
  if (!all.contains('{{') && looksContract && !RegExp(r'\d').hasMatch(all)) {
    out.add(Suggestion('numbers', SuggestionKind.missing,
        'Le contrat ne contient aucun chiffre (montant, durée, date…) : vérifiez que les informations essentielles sont indiquées.'));
  }
  return out;
}

void _fixPara(DocModel m, String id, String Function(String) f) {
  for (final b in m.blocks) {
    if (b is Paragraph && b.id == id) {
      _setText(b, f);
      return;
    }
  }
}

String _excerpt(String s) {
  final t = s.trim();
  return t.length <= 48 ? t : '${t.substring(0, 48)}…';
}
