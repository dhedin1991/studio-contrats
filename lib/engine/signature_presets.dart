import 'signature.dart';

/// Modèle de présentation d'un bloc de signature : mention, cadre, ligne.
/// Il ne change ni le tracé ni le nom du signataire.
class SignaturePreset {
  const SignaturePreset(this.id, this.name, this.header, {this.frame = false, this.showLine = true, this.dotted = false});

  final String id;
  final String name;
  final String header;
  final bool frame;
  final bool showLine;
  final bool dotted;

  void applyTo(SignatureSpec s) {
    s
      ..header = header
      ..frame = frame
      ..showLine = showLine
      ..dotted = dotted;
  }
}

const kSignaturePresets = <SignaturePreset>[
  SignaturePreset('classique', 'Classique', ''),
  SignaturePreset('approuve', 'Lu et approuvé', 'Lu et approuvé, bon pour accord'),
  SignaturePreset('societe', 'Pour la société', 'Pour la société'),
  SignaturePreset('mention', 'Bon pour accord', 'Bon pour accord', dotted: true),
  SignaturePreset('lieu', 'Lieu et date', 'Fait à ____________, le ____________', dotted: true),
  SignaturePreset('cadre', 'Encadré', 'Signature', frame: true),
  SignaturePreset('cachet', 'Signature et cachet', 'Signature et cachet', frame: true, dotted: true),
  SignaturePreset('paraphe', 'Paraphe', 'Paraphe', frame: true, showLine: false),
  SignaturePreset('pointille', 'Pointillés', '', dotted: true),
  SignaturePreset('seule', 'Signature seule', '', showLine: false),
];
