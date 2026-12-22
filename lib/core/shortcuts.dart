import 'package:flutter/widgets.dart' show SingleActivator;
import 'package:flutter/services.dart';

/// Raccourcis clavier de l'application. La liste sert à la fois à les activer,
/// à les afficher dans le mode d'emploi et dans les Paramètres.
class AppShortcut {
  const AppShortcut(this.id, this.group, this.label, this.activator);

  final String id;
  final String group;
  final String label;
  final SingleActivator activator;

  String get keys {
    final a = activator;
    final k = a.trigger;
    final name = _keyNames[k] ?? k.keyLabel;
    return [
      if (a.control) 'Ctrl',
      if (a.alt) 'Alt',
      if (a.shift) 'Maj',
      name.length == 1 ? name.toUpperCase() : name,
    ].join(' + ');
  }
}

final _keyNames = <LogicalKeyboardKey, String>{
  LogicalKeyboardKey.enter: 'Entrée',
  LogicalKeyboardKey.tab: 'Tab',
  LogicalKeyboardKey.delete: 'Suppr',
  LogicalKeyboardKey.escape: 'Échap',
  LogicalKeyboardKey.comma: ',',
  LogicalKeyboardKey.arrowLeft: '←',
  LogicalKeyboardKey.arrowRight: '→',
  LogicalKeyboardKey.arrowUp: '↑',
  LogicalKeyboardKey.arrowDown: '↓',
  LogicalKeyboardKey.equal: '+',
  LogicalKeyboardKey.minus: '−',
};

const kGlobalGroup = 'Général';
const kEditorGroup = 'Éditeur';

SingleActivator _c(LogicalKeyboardKey k, {bool shift = false, bool alt = false}) =>
    SingleActivator(k, control: true, shift: shift, alt: alt);

/// Raccourcis valables partout dans l'application.
final kGlobalShortcuts = <AppShortcut>[
  AppShortcut('newDoc', kGlobalGroup, 'Nouveau document', _c(LogicalKeyboardKey.keyN)),
  AppShortcut('openDocs', kGlobalGroup, 'Mes documents', _c(LogicalKeyboardKey.keyO)),
  AppShortcut('notes', kGlobalGroup, 'Bloc-notes', _c(LogicalKeyboardKey.keyN, shift: true)),
  AppShortcut('dashboard', kGlobalGroup, 'Tableau de bord', _c(LogicalKeyboardKey.keyD, shift: true)),
  AppShortcut('trash', kGlobalGroup, 'Corbeille', _c(LogicalKeyboardKey.delete, shift: true)),
  AppShortcut('settings', kGlobalGroup, 'Paramètres', _c(LogicalKeyboardKey.comma)),
  AppShortcut('help', kGlobalGroup, "Mode d'emploi", const SingleActivator(LogicalKeyboardKey.f1)),
  AppShortcut('search', kGlobalGroup, 'Aller à la recherche', _c(LogicalKeyboardKey.keyF)),
  AppShortcut('search2', kGlobalGroup, 'Aller à la recherche', _c(LogicalKeyboardKey.keyK)),
  AppShortcut('closeTab', kGlobalGroup, "Fermer l'onglet actif", _c(LogicalKeyboardKey.keyW)),
  AppShortcut('closeAll', kGlobalGroup, 'Tout fermer', _c(LogicalKeyboardKey.keyW, shift: true)),
  AppShortcut('nextTab', kGlobalGroup, 'Onglet suivant', _c(LogicalKeyboardKey.tab)),
  AppShortcut('prevTab', kGlobalGroup, 'Onglet précédent', _c(LogicalKeyboardKey.tab, shift: true)),
  AppShortcut('lock', kGlobalGroup, "Verrouiller l'application", _c(LogicalKeyboardKey.keyL)),
  AppShortcut('toggleNav', kGlobalGroup, 'Afficher / masquer le Navigateur', _c(LogicalKeyboardKey.keyB, shift: true)),
  AppShortcut('toggleHistory', kGlobalGroup, "Afficher / masquer l'Historique", _c(LogicalKeyboardKey.keyH, shift: true)),
  AppShortcut('toggleView', kGlobalGroup, 'Basculer liste / colonnes', _c(LogicalKeyboardKey.keyV, shift: true)),
  AppShortcut('modeTabs', kGlobalGroup, 'Fenêtres en onglets', _c(LogicalKeyboardKey.digit1, alt: true)),
  AppShortcut('modeCascade', kGlobalGroup, 'Fenêtres en cascade', _c(LogicalKeyboardKey.digit2, alt: true)),
  AppShortcut('modeColumns', kGlobalGroup, 'Fenêtres en colonnes', _c(LogicalKeyboardKey.digit3, alt: true)),
  AppShortcut('modeTile', kGlobalGroup, 'Fenêtres en mosaïque', _c(LogicalKeyboardKey.digit4, alt: true)),
  AppShortcut('zoomIn', kGlobalGroup, 'Zoom avant', _c(LogicalKeyboardKey.equal)),
  AppShortcut('zoomOut', kGlobalGroup, 'Zoom arrière', _c(LogicalKeyboardKey.minus)),
  AppShortcut('zoomReset', kGlobalGroup, 'Zoom 100 %', _c(LogicalKeyboardKey.digit0)),
];

/// Variantes supplémentaires (pavé numérique, touche +) : même action, non listées.
final kShortcutAliases = <String, List<SingleActivator>>{
  'zoomIn': [
    _c(LogicalKeyboardKey.add),
    _c(LogicalKeyboardKey.numpadAdd),
    _c(LogicalKeyboardKey.equal, shift: true),
  ],
  'zoomOut': [_c(LogicalKeyboardKey.numpadSubtract)],
  'zoomReset': [_c(LogicalKeyboardKey.numpad0)],
  'redo': [_c(LogicalKeyboardKey.keyZ, shift: true)],
};

/// Raccourcis de l'éditeur de documents.
final kEditorShortcuts = <AppShortcut>[
  AppShortcut('find', kEditorGroup, 'Rechercher dans le document', _c(LogicalKeyboardKey.keyF)),
  AppShortcut('replace', kEditorGroup, 'Rechercher et remplacer', _c(LogicalKeyboardKey.keyH)),
  AppShortcut('pasteImage', kEditorGroup, 'Coller une image du presse-papiers', _c(LogicalKeyboardKey.keyV, shift: true)),
  AppShortcut('save', kEditorGroup, 'Enregistrer maintenant', _c(LogicalKeyboardKey.keyS)),
  AppShortcut('undo', kEditorGroup, 'Annuler', _c(LogicalKeyboardKey.keyZ)),
  AppShortcut('redo', kEditorGroup, 'Rétablir', _c(LogicalKeyboardKey.keyY)),
  AppShortcut('bold', kEditorGroup, 'Gras', _c(LogicalKeyboardKey.keyB)),
  AppShortcut('italic', kEditorGroup, 'Italique', _c(LogicalKeyboardKey.keyI)),
  AppShortcut('underline', kEditorGroup, 'Souligné', _c(LogicalKeyboardKey.keyU)),
  AppShortcut('alignLeft', kEditorGroup, 'Aligner à gauche', _c(LogicalKeyboardKey.keyL, shift: true)),
  AppShortcut('alignCenter', kEditorGroup, 'Centrer', _c(LogicalKeyboardKey.keyE, shift: true)),
  AppShortcut('alignRight', kEditorGroup, 'Aligner à droite', _c(LogicalKeyboardKey.keyR, shift: true)),
  AppShortcut('alignJustify', kEditorGroup, 'Justifier', _c(LogicalKeyboardKey.keyJ, shift: true)),
  AppShortcut('pageBreak', kEditorGroup, 'Saut de page', _c(LogicalKeyboardKey.enter)),
  AppShortcut('bullets', kEditorGroup, 'Liste à puces', _c(LogicalKeyboardKey.digit8, shift: true)),
  AppShortcut('numbered', kEditorGroup, 'Liste numérotée', _c(LogicalKeyboardKey.digit7, shift: true)),
  AppShortcut('panel', kEditorGroup, 'Afficher / masquer le panneau Calques', _c(LogicalKeyboardKey.keyP, shift: true)),
  AppShortcut('dupElement', kEditorGroup, "Dupliquer l'élément sélectionné", _c(LogicalKeyboardKey.keyD)),
  AppShortcut('delElement', kEditorGroup, "Supprimer l'élément sélectionné",
      const SingleActivator(LogicalKeyboardKey.delete, alt: true)),
  AppShortcut('deselect', kEditorGroup, 'Désélectionner', const SingleActivator(LogicalKeyboardKey.escape)),
  AppShortcut('nudgeLeft', kEditorGroup, "Déplacer l'élément (1 pt)",
      const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true)),
  AppShortcut('nudgeRight', kEditorGroup, "Déplacer l'élément (1 pt)",
      const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true)),
  AppShortcut('nudgeUp', kEditorGroup, "Déplacer l'élément (1 pt)",
      const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true)),
  AppShortcut('nudgeDown', kEditorGroup, "Déplacer l'élément (1 pt)",
      const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true)),
];
