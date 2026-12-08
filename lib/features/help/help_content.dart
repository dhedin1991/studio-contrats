/// Mode d'emploi intégré. Chaque chapitre est une liste de paragraphes.
/// Les fonctions annoncées « à venir » sont indiquées comme telles.
class HelpChapter {
  const HelpChapter(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

const kHelpChapters = <HelpChapter>[
  HelpChapter('Prise en main', [
    'Studio Contrats sert à créer, rédiger et gérer des contrats et des documents professionnels, sans connaître Word.',
    'Au démarrage, le Tableau de bord résume votre activité : anneaux de suivi, activité des 7 derniers jours, travaux en cours, historique et aperçu du dernier document.',
    'Pour commencer : bouton « Nouveau document » (barre d’outils ou tableau de bord), choisissez un titre et une catégorie, puis écrivez.',
    'Tout fonctionne hors connexion. Vos documents sont enregistrés sur l’appareil, automatiquement.',
  ]),
  HelpChapter("Organisation de l'écran", [
    'En haut : la barre de menus (Fichier, Affichage, Fenêtre, Outils, Aide) et la barre de recherche.',
    'Sous les menus : la barre d’outils avec « Nouveau document », « Bloc-notes », les boutons de disposition des fenêtres, « Tout fermer » et le zoom.',
    'À gauche : le Navigateur (arbre des rubriques). Au centre : vos fenêtres. En bas : le panneau Historique. Tout en bas : la barre d’état (état, mode hors connexion, zoom).',
    'Le Navigateur et le panneau Historique se masquent depuis le menu Affichage ou les Paramètres.',
    'Sur téléphone : le Navigateur s’ouvre avec le bouton ☰, et les menus sont regroupés dans le bouton ⋮.',
  ]),
  HelpChapter('Fenêtres : onglets, cascade, colonnes, mosaïque', [
    'Onglets : comme dans un navigateur. Chaque document ou rubrique s’ouvre dans un nouvel onglet.',
    'Cascade : chaque ouverture crée une fenêtre flottante, décalée de la précédente. Déplacez-la par sa barre de titre, redimensionnez-la par le coin bas-droit, double-cliquez sur la barre de titre pour la remettre en onglet.',
    'Colonnes : chaque ouverture crée une colonne côte à côte (4 au maximum).',
    'Mosaïque : les fenêtres se répartissent en grille (6 au maximum).',
    'Changer de disposition réorganise immédiatement ce qui est déjà ouvert. Le choix est mémorisé.',
    'Tout fermer : ferme tous les onglets et toutes les fenêtres (les documents restent enregistrés).',
    'Glissez un onglet sur une autre colonne pour l’y déplacer.',
  ]),
  HelpChapter('Recherche', [
    'La barre en haut cherche dans vos documents (titre) et dans les rubriques du logiciel.',
    'Tapez quelques lettres : les résultats s’affichent sous la barre. Cliquez sur un résultat pour l’ouvrir.',
  ]),
  HelpChapter('Écrire un document', [
    'L’éditeur affiche de vraies pages A4 : ce que vous voyez est ce qui sera exporté et imprimé.',
    'La barre de mise en forme permet : police, taille, gras, italique, souligné, couleur, alignement, listes numérotées ou à puces, titres, tableaux, saut de page.',
    'Les pages se créent automatiquement quand le texte dépasse. Les titres ne restent pas seuls en bas de page.',
    'Enregistrement automatique quelques instants après chaque modification, et sauvegarde d’une version toutes les 5 minutes. Si l’application se ferme, rien n’est perdu.',
  ]),
  HelpChapter('Documents : classer et retrouver', [
    'Mes contrats, Mes documents et Favoris listent vos documents. Chaque ligne a une étoile (favori) et un menu : renommer, marquer comme finalisé ou remettre en brouillon, supprimer (avec confirmation).',
    'Un document « finalisé » compte dans l’anneau « Finalisés » du tableau de bord ; un brouillon apparaît dans « Travaux en cours ».',
  ]),
  HelpChapter('Tableau de bord', [
    'Anneaux : part de documents finalisés, favoris, actifs sur 7 jours et contrats.',
    'Graphique : nombre d’actions par jour sur la dernière semaine.',
    'Historique : les dernières actions (création, modification, renommage, suppression…).',
    'Aperçu : première page du dernier document modifié ; cliquez pour l’ouvrir.',
  ]),
  HelpChapter('Bloc-notes', [
    'Menu Outils ▸ Bloc-notes, ou bouton de la barre d’outils.',
    'Créez autant de notes que vous voulez. Elles s’enregistrent toutes seules. Le bouton corbeille supprime la note après confirmation.',
  ]),
  HelpChapter('Affichage : thèmes, zoom, densité', [
    'Paramètres ▸ Thème : 13 thèmes (sombres et clairs). Le changement est immédiat.',
    'Zoom : de 70 % à 300 %. Raccourcis Ctrl + (agrandir), Ctrl − (réduire), Ctrl 0 (100 %), ou le contrôle − / + dans la barre d’outils et la barre d’état.',
    'Densité : Compact (le plus d’informations à l’écran, par défaut), Normal, Aéré (plus d’espace). Réglage dans Paramètres ▸ Densité ou menu Affichage.',
  ]),
  HelpChapter('Sécurité : identifiant, mot de passe, empreinte', [
    'Paramètres ▸ Sécurité : choisissez vous-même un identifiant (3 caractères minimum) et un mot de passe (6 minimum, à confirmer).',
    'Une fois la protection activée, un écran de connexion s’affiche à chaque ouverture. Sur Android, l’application se reverrouille quand vous la quittez. Menu Outils ▸ Verrouiller maintenant (ou l’icône cadenas) verrouille à tout moment.',
    'Empreinte digitale : activez « Verrou par empreinte » (ou Windows Hello sur ordinateur) dans Paramètres ▸ Sécurité. Il faut que l’appareil ait déjà une empreinte enregistrée. Le mot de passe reste toujours possible.',
    'Après 5 erreurs, la connexion est bloquée 30 secondes.',
    'Le mot de passe n’est jamais conservé en clair. Il ne peut pas être récupéré : notez-le en lieu sûr.',
  ]),
  HelpChapter('Bientôt disponible', [
    'Phase 3 : images, arrière-plans, filigranes, logos, en-têtes et pieds de page, calques.',
    'Phase 4 : atelier de cachets (texte en arc de cercle) et atelier de signatures.',
    'Phase 5 : catalogue de modèles, champs automatiques, assistant de rédaction.',
    'Phase 6 : export PDF et Word (DOCX), impression, contrôle qualité avant export.',
    'Phase 7 : synchronisation Android ↔ Windows et sauvegarde.',
    'Les rubriques concernées sont déjà visibles dans le Navigateur et indiquent leur phase.',
  ]),
  HelpChapter('Raccourcis clavier', [
    'Ctrl + : zoom avant · Ctrl − : zoom arrière · Ctrl 0 : zoom 100 %.',
    'Double-clic sur la barre d’une fenêtre flottante : la remettre en onglet.',
  ]),
];
