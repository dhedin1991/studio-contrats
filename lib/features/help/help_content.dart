/// Mode d'emploi intégré. Chaque chapitre est une liste de paragraphes.
/// Les fonctions annoncées « à venir » sont indiquées comme telles.
class HelpChapter {
  const HelpChapter(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

const kHelpChapters = <HelpChapter>[
  HelpChapter('Premiers pas en 10 minutes', [
    '1. Ouvrez « Mes modèles » dans le Navigateur à gauche (sur téléphone : bouton ☰).',
    '2. Touchez un modèle, par exemple « Contrat de prêt avec intérêts ». Un assistant s’ouvre avec l’aperçu de la page en direct.',
    '3. Choisissez un design et une palette. Ajoutez votre en-tête d’entreprise et votre logo si vous le souhaitez.',
    '4. Remplissez le formulaire : chaque case a son étiquette au-dessus. Les contacts déjà enregistrés se choisissent avec « Choisir dans mes contacts ».',
    '5. Touchez « Créer le document » : le contrat s’ouvre dans l’éditeur. Modifiez le texte comme dans Word : gras, listes, tableaux, titres.',
    '6. Menu + ▸ Cachet et Signature pour les ajouter. Déplacez-les au doigt ou à la souris, tournez-les, changez leur taille.',
    '7. Touchez « Exporter » : le logiciel vérifie le document, puis enregistre un PDF ou un Word.',
    'Rien n’est perdu en route : le document s’enregistre tout seul et chaque version reste dans l’historique.',
  ]),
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
    'Annuler / Rétablir : boutons en tête de la barre de mise en forme, ou Ctrl+Z et Ctrl+Y. Cela annule aussi les changements de design, d’images et de structure. Outils ▸ Historique des versions permet de revenir à une version plus ancienne du document.',
  ]),
  HelpChapter('Documents : classer, corbeille, brouillons', [
    'Mes contrats, Mes documents et Favoris listent vos documents. Chaque ligne a une étoile (favori) et un menu : renommer, marquer comme finalisé ou remettre en brouillon, supprimer.',
    'Brouillons : tous les documents non finalisés. Un document « finalisé » compte dans l’anneau « Finalisés » du tableau de bord.',
    'Corbeille : un document supprimé n’est pas perdu. Ouvrez Documents ▸ Corbeille pour le restaurer, ou pour le supprimer définitivement (avec confirmation). « Vider la corbeille » supprime tout d’un coup.',
    'Affichage en liste ou en colonnes (vignettes) : bouton de bascule en haut de chaque page, ou Maj+Ctrl+V.',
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
      'Apparence : sombre par défaut pour ménager les yeux ; « Suivre le système » suit le mode clair ou sombre de votre appareil. Paramètres ▸ Apparence, puis choisissez un thème sombre et un thème clair.',
    'Papier de rédaction : le papier peut être sombre pendant que vous écrivez (bouton papier dans la barre du bas de l’éditeur, ou Paramètres). C’est un confort d’affichage seulement : le PDF, le Word et l’impression gardent exactement les couleurs du document, sur papier blanc. Les images ne changent jamais.',
  ]),
  HelpChapter('Sécurité : identifiant, mot de passe, empreinte', [
    'Paramètres ▸ Sécurité : choisissez vous-même un identifiant (3 caractères minimum) et un mot de passe (6 minimum, à confirmer).',
    'Une fois la protection activée, un écran de connexion s’affiche à chaque ouverture. Sur Android, l’application se reverrouille quand vous la quittez. Menu Outils ▸ Verrouiller maintenant (ou l’icône cadenas) verrouille à tout moment.',
    'Empreinte digitale : activez « Verrou par empreinte » (ou Windows Hello sur ordinateur) dans Paramètres ▸ Sécurité. Il faut que l’appareil ait déjà une empreinte enregistrée. Le mot de passe reste toujours possible.',
    'Après 5 erreurs, la connexion est bloquée 30 secondes.',
    'Le mot de passe n’est jamais conservé en clair. Il ne peut pas être récupéré : notez-le en lieu sûr.',
  ]),
  HelpChapter('Images, logos, arrière-plans, filigranes', [
    'Les rubriques Images, Logos et Arrière-plans sont des bibliothèques : « Importer » ouvre la galerie (téléphone) ou vos dossiers (ordinateur). Formats : PNG, JPG, WebP, GIF, BMP. Le bouton « Exemples » (Arrière-plans) ajoute des fonds pour essayer.',
    'Dans un document, ouvrez le panneau Calques (bouton « Calques » en bas de l’éditeur, ou Maj+Ctrl+P). Boutons : Image, Logo, Cachet, Signatures, Arrière-plan, Filigrane, En-tête, Pied de page.',
    'Glissez une image avec la souris ou le doigt, n’importe où sur la page, comme dans Word. Les poignées d’angle changent sa taille. Le panneau règle aussi la rotation, la transparence, devant ou derrière le texte, et les pages concernées (toutes, la première, ou certaines).',
    'Emplacements prédéfinis : haut gauche/centre/droite, centre, bas gauche/centre/droite, arrière-plan.',
    'Verrouiller empêche tout déplacement par accident (les arrière-plans sont verrouillés d’office). Dupliquer, avancer, reculer et supprimer sont dans le même panneau.',
    'Filigrane texte : choisissez le texte, la taille et la couleur ; il se place au centre, en diagonale.',
  ]),
  HelpChapter('En-têtes, pieds de page et marges', [
    'En-tête : choisissez un modèle, ajoutez votre logo, le nom de l’entreprise, l’adresse, le téléphone, l’e-mail et les références, puis réglez couleurs et alignement. Au choix : première page seulement, ou toutes les pages.',
    'Rubrique « Mes en-têtes » : créez des en-têtes personnels réutilisables dans tous vos documents.',
    'Pied de page : texte libre et numérotation automatique des pages.',
    'Marges : dans la mise en page du document, choisissez « Au ras du bord » (5 mm), Étroites (12 mm), Normales (25 mm) ou Larges (35 mm), ou saisissez vos propres valeurs en millimètres.',
  ]),
  HelpChapter('Atelier de cachets', [
    'Rubrique Ateliers ▸ Cachets. Choisissez la forme : circulaire, ovale, rectangulaire, carré ou rectangle arrondi.',
    'Ajoutez autant de textes que vous voulez. Chaque texte peut être droit, en arc en haut ou en arc en bas ; réglez la taille, l’espacement des lettres, la distance par rapport au bord, le gras et l’inclinaison.',
    'Réglez la couleur, l’épaisseur du contour, le double contour, la transparence, l’orientation et les proportions. Ajoutez un logo au centre si vous le souhaitez.',
    'L’aperçu change en direct. « Enregistrer » place le cachet dans votre bibliothèque ; cliquez-le plus tard pour le modifier (« Mettre à jour » ou « Enregistrer une copie »).',
    'Dans un document : panneau Calques ▸ Cachet. Il se place en bas à droite, devant le texte ; déplacez-le, agrandissez-le, tournez-le, changez sa transparence, remplacez-le ou supprimez-le.',
    'Les arcs de texte suivent un cercle : sur une forme ovale ou rectangulaire, ils restent des arcs de cercle.',
  ]),
  HelpChapter('Atelier de signatures', [
    'Rubrique Ateliers ▸ Signatures. Dessinez avec le doigt, le stylet ou la souris, ou importez une image de votre signature.',
    'Ajoutez le nom du signataire, sa fonction et la date, choisissez la couleur, l’épaisseur du trait et la transparence. « Enregistrer » conserve le bloc dans la bibliothèque, modifiable ensuite.',
    'Vous devez cocher que la signature est la vôtre, ou que vous avez l’accord de la personne : ne reproduisez jamais la signature d’un tiers sans autorisation.',
    'Dans un document : panneau Calques ▸ Signatures. Dispositions : une signature en bas à droite, en bas à gauche, au centre, deux côte à côte, trois signataires. Ensuite chaque signature se déplace comme une image.',
    'Attention : c’est une signature visuelle (une image dans le document). Elle ne remplace pas une signature électronique certifiée avec vérification d’identité et traçabilité.',
  ]),
  HelpChapter('Modèles, champs automatiques, assistant', [
    'Rubrique « Mes modèles » : plus de 50 modèles rédigés (prêts, financement, travail, commerce, partenariats, prestations, accords, documents administratifs, courriers). Recherchez, filtrez par catégorie, puis cliquez un modèle pour créer un document à partir de lui. « Page vierge » permet toujours de partir de zéro.',
    'Ce sont des bases de rédaction à vérifier et à adapter à la législation applicable ; elles ne remplacent pas un conseil juridique.',
    'Chaque contrat créé depuis un modèle commence par une note rouge « À SUPPRIMER AVANT ENVOI » : le texte n’a pas été validé par un juriste. Faites-le relire par un avocat, un notaire ou un juriste, puis supprimez cette note. Tant qu’elle est présente, le contrôle avant exportation vous le signale.',
    'Champs automatiques : écrivez {{nom_client}}, {{montant}}, {{date}}… dans le texte (ou Outils ▸ Champs automatiques, puis le bouton du champ, à l’endroit du curseur). Remplissez chaque valeur une seule fois : l’aperçu la reprend partout. Un champ vide reste visible sous la forme {{nom}}, pour ne rien oublier.',
    'Dans l’éditeur, la zone de rédaction montre les champs {{ainsi}} ; l’aperçu A4 montre les valeurs.',
    'Modèles personnels : Outils ▸ Enregistrer comme modèle. Le texte, l’en-tête, le pied de page, les images, cachets, signatures et valeurs des champs sont repris.',
    'Assistant de rédaction (Outils ▸ Assistant de rédaction) : il fonctionne hors connexion et propose des corrections simples (espaces en double, majuscules, ponctuation, lignes vides, informations manquantes, mention « Fait à … le … »). Chaque suggestion se corrige ou s’ignore : rien n’est modifié sans votre accord. La correction orthographique complète et la rédaction par intelligence artificielle demandent Internet ou un service payant et ne sont pas incluses.',
  ]),
  HelpChapter('Créer un contrat pas à pas', [
    'Rubrique « Mes modèles » : touchez un modèle. Un assistant s’ouvre avec l’aperçu de la page en direct.',
    '1. Choisissez un design (Prestige, Institution, Moderne, Classique, Élégance, Notarial, Entreprise, Minimal) et une palette de couleurs. 2. Si vous le souhaitez, ajoutez l’en-tête de votre entreprise (nom, adresse, téléphone, e-mail, logo). 3. Remplissez le formulaire : parties, montants, dates. Ce qui reste vide apparaît entre {{accolades}} pour être complété plus tard.',
    'Plus tard, vous pouvez changer le design depuis l’éditeur : le texte n’est jamais modifié, seuls les cadres, bandeaux, polices et couleurs des titres changent.',
    'Cachets et signatures : chacun reste modifiable. Dans un document, sélectionnez-le puis, dans le panneau Calques, touchez « Modifier le cachet » ou « Modifier la signature » : l’atelier s’ouvre et le document se met à jour au même endroit.',
    'Les ateliers proposent des modèles prêts à personnaliser : 16 cachets (ronds, ovales, « PAYÉ », « APPROUVÉ », « CERTIFIÉ CONFORME »…) et 10 présentations de signature (« Lu et approuvé », encadré, paraphe…).',
  ]),
  HelpChapter('Insérer et retoucher dans l’éditeur', [
    'Le bouton + de la barre de mise en forme (menu « Insérer ») ajoute : image, image du presse-papiers (Ctrl+Maj+V), logo, cachet, signature, page de garde, table des matières, filigrane BROUILLON, saut de page et tableau. Sous Windows, vous pouvez aussi glisser une image depuis l’Explorateur directement sur la page.',
    'Tous les éléments ajoutés se déplacent, se redimensionnent, se tournent et se rendent transparents ; verrouillez-les pour éviter de les bouger par erreur. « Fonds, filigranes, en-tête… » ouvre le panneau Calques.',
    'Modifier la casse (bouton Aa) : sélectionnez du texte puis choisissez première lettre de la phrase, minuscules, MAJUSCULES ou majuscule à chaque mot ; la mise en forme est conservée. « Reproduire la mise en forme » (pinceau) : sélectionnez un texte modèle, cliquez sur le pinceau, sélectionnez le texte à modifier puis cliquez de nouveau. Le texte en exposant ou en indice n’est pas encore disponible (€, ², ³ se trouvent dans les symboles).',
    'Polices : trente polices libres sont fournies. Les polices de Microsoft Word (Calibri, Arial, Times New Roman, Century Gothic…) sont protégées et ne peuvent pas être copiées dans un logiciel : le logiciel propose des équivalents (Carlito pour Calibri, Liberation Sans pour Arial, Liberation Serif pour Times New Roman, Gelasio pour Georgia, Cousine pour Courier New, Poppins pour Century Gothic, Comic Neue pour Comic Sans, Anton pour Impact, etc.). Pour un contrat sérieux, essayez Libre Baskerville, EB Garamond ou Crimson Pro ; Playfair Display ou Cinzel pour les titres ; Montserrat, Open Sans ou Roboto pour un style moderne ; Dancing Script pour une écriture manuscrite. Les polices sont intégrées au PDF, qui reste donc identique à l’aperçu. Dans le fichier Word, seul le nom de la police est enregistré : pour Calibri, Cambria, Arial, Times New Roman, Georgia et Courier New, Word utilise la vraie police (mêmes dimensions, donc même pagination) ; pour les autres, si Word ne les a pas installées, il en affiche une autre et la mise en page peut changer.',
    'Mise en forme du texte : gras, italique, souligné, barré, couleur du texte, surlignage (6 couleurs ou aucun) et « Effacer la mise en forme » dans la barre. Le bouton symboles insère € £ § © ° n° ² ½ « » – — • ✓ ☐ et la date du jour. Barré et surlignage sont conservés dans le PDF et dans Word.',
    'Rechercher et remplacer : Ctrl+F pour chercher, Ctrl+H (ou Outils ▸ Rechercher et remplacer) pour remplacer une occurrence ou toutes. La mise en forme est conservée et Ctrl+Z annule. Le nombre de mots s’affiche en bas.',
    'Tableaux : placez le curseur dans une cellule puis menu + ▸ « Tableau : couleur de fond » (cellule ou ligne entière). « Première ligne en en-tête » grise la ligne et la répète en haut de chaque page.',
    'Tableaux, suite : le menu + propose d’insérer une ligne au-dessus ou une colonne à gauche, et « Largeur des colonnes… » règle chaque colonne en pourcentage (ou « Égaliser »).',
    'Liens : sélectionnez un texte puis le bouton lien de la barre (maillon) et saisissez une adresse web ou un e-mail ; le texte devient bleu souligné. Le lien est cliquable dans le PDF et dans Word. « Retirer le lien » remet le texte normal.',
    'Colonnes de texte : placez le curseur dans un paragraphe, menu + ▸ « Colonnes de texte… », choisissez 1, 2 ou 3 colonnes et la zone concernée (ce paragraphe, les paragraphes qui l’entourent jusqu’au tableau ou saut de page, ou tout le document). Le texte coule d’une colonne à l’autre dans l’aperçu A4, le PDF et le Word ; sur la dernière page de la zone, les colonnes sont équilibrées. Dans l’éditeur, vous continuez d’écrire normalement. Pour revenir à une seule colonne, choisissez « 1 colonne ».',
    'Fusionner des cellules : placez le curseur dans une cellule, menu + ▸ « Fusionner avec la cellule de droite » (répétez pour en réunir plus), ou « Scinder la cellule fusionnée ». Les textes réunis se placent dans la cellule de gauche. Les fusions sont conservées dans le PDF et dans Word, mais ajouter ou supprimer une colonne les défait.',
    'Table des matières : donnez le style Titre 1 ou Titre 2 à vos titres (les articles des modèles l’ont déjà), puis menu + ▸ Table des matières. Après toute modification, choisissez « Mettre à jour la table des matières » pour recalculer les numéros de page.',
    'Filigrane BROUILLON : un clic pour l’ajouter, un autre pour le retirer avant l’envoi de la version finale.',
  ]),
  HelpChapter('Ouvrir un contrat Word, PDF ou texte', [
    'Menu Fichier ▸ « Ouvrir un contrat Word, PDF ou texte… » (ou le bouton « Ouvrir un contrat » de la barre d’outils) : choisissez un fichier .docx (Word), .pdf ou .txt sur votre téléphone ou votre ordinateur.',
    'Word : le texte, la mise en forme, les tableaux, les listes, les marges et les images sont repris. Les logos, cachets et signatures deviennent des éléments libres que vous pouvez déplacer, agrandir, tourner, rendre transparents ou supprimer.',
    'PDF : le texte et les zones graphiques repérées sont repris. La découpe des images est une estimation ; vérifiez le résultat.',
    'Un PDF scanné (photo de page) n’a pas de texte et ne peut pas être ouvert : demandez la version Word. Le format .doc ancien doit d’abord être enregistré en .docx dans Word.',
    'Un cachet ou une signature importé reste une image. Pour un cachet ou une signature modifiable, recréez-le dans l’atelier et supprimez l’image.',
  ]),
  HelpChapter('Factures, bons de livraison et virements', [
    'Ouvrez « Factures et virements » dans le Navigateur. Choisissez le type de document. Factures : facture, proforma, acompte, avoir, facture de livraison, bon de livraison. Ordres de virement : simple, permanent, international ou groupé.',
    'Renseignez « Mes coordonnées (émetteur) » : nom, adresse, SIRET, numéro de TVA, banque, IBAN et BIC. Ces informations sont mémorisées pour les documents suivants.',
    'Dans l’assistant : choisissez la présentation (pour les factures : Classique, Moderne, Bancaire ou Géométrique), le client (ou « Choisir dans mes contacts »), les lignes (désignation, quantité, prix, TVA) et le compte bancaire. Les totaux, la TVA et le montant en lettres se calculent seuls.',
    'La carte « Mon logo » ajoute votre logo en haut à droite de la première page ; il reste un élément libre que vous pouvez déplacer ou remplacer.',
    'La numérotation est automatique (un préfixe selon le type, l’année, puis 001, 002…) et reste modifiable. Le document créé s’ouvre dans l’éditeur : tout reste modifiable, avec cachet et signature.',
    'La devise par défaut est l’euro ; la livre, le franc suisse, le dollar et le dollar canadien sont aussi disponibles.',
  ]),
  HelpChapter('Questions fréquentes', [
    'Je ne retrouve pas un document : utilisez la barre de recherche en haut, ou la rubrique « Corbeille » du Navigateur. Un document supprimé y reste récupérable.',
    'J’ai fermé le logiciel sans enregistrer : rouvrez le document, l’enregistrement automatique l’a conservé. Sinon, ouvrez l’historique des versions.',
    'Un champ {{comme_ceci}} s’affiche dans mon contrat : il n’est pas rempli. Ouvrez Outils ▸ Champs automatiques et saisissez sa valeur.',
    'Mon cachet ou ma signature ne se modifie pas : s’il vient d’une image importée, c’est normal. Recréez-le dans l’atelier pour qu’il reste modifiable.',
    'Le PDF diffère de l’aperçu : il doit être identique. Si ce n’est pas le cas, vérifiez que la police existe sur l’appareil et signalez-le avec une capture.',
    'Passer d’un appareil à l’autre : Sauvegarde et synchronisation ▸ créer une sauvegarde sur l’un, la restaurer (Fusionner) sur l’autre.',
    'Mes données sont-elles envoyées sur Internet ? Non. Rien ne quitte votre appareil sans que vous le décidiez.',
    'Les modèles de contrat sont des bases à vérifier et à adapter à la législation de votre pays ; ils ne remplacent pas un conseil juridique.',
  ]),
  HelpChapter('Clients et partenaires', [
    'Ouvrez « Clients et partenaires » dans le Navigateur : « Nouveau contact » enregistre une personne ou une entreprise (adresse, identification, banque, IBAN, BIC), classée comme client, partenaire ou fournisseur.',
    'Dans l’assistant d’un contrat, d’une facture ou d’un virement, le bouton « Choisir dans mes contacts » remplit automatiquement les champs correspondants. Vous pouvez ensuite tout modifier.',
    'Le carnet est inclus dans la sauvegarde et la synchronisation entre vos appareils.',
  ]),
  HelpChapter('Contrôle avant export', [
    'Avant l’export, le logiciel relève les incohérences évidentes : montant en chiffres différent du montant en lettres, date de fin avant la date de début, date qui n’existe pas, parties identiques, taux d’intérêt inhabituel, passages restés à compléter. C’est une aide à la relecture, pas un avis juridique, et le document n’est jamais modifié.',
  ]),
  HelpChapter('Comparer deux versions', [
    'Dans l’éditeur, ouvrez l’historique des versions et touchez « Comparer » à côté d’une version : les lignes supprimées sont en rouge barré, les lignes ajoutées en vert. Rien n’est modifié.',
  ]),
  HelpChapter('Registre des contrats', [
    'Les contrats créés avec l’assistant reçoivent un numéro automatique (CT-2027-001, puis 002…). Le « Registre des contrats » les liste tous avec leurs parties, leur montant et leur date ; touchez une ligne pour ouvrir le document.',
    '« Exporter (Excel) » enregistre le registre en fichier .csv qui s’ouvre directement dans Excel.',
  ]),
  HelpChapter('Exporter et imprimer', [
    'Dans l’éditeur : bouton « Exporter » (barre du bas) ou Outils ▸ Exporter.',
    'Contrôle qualité : avant l’export, le logiciel signale champs non remplis, images qui dépassent, signatures ou cachets mal placés, éléments qui se chevauchent, pages vides. Il ne modifie jamais le document tout seul.',
    'Choisissez PDF (identique à l’aperçu) ou Word (.docx, modifiable), les pages à exporter (par exemple 1-3, 5) et l’orientation portrait ou paysage. L’aperçu des pages s’affiche avant l’enregistrement.',
    '« Imprimer » ouvre la fenêtre d’impression de l’appareil (imprimante, copies, aperçu).',
    'Word : les textes, tableaux, images, en-têtes, pieds de page, filigranes et le décor des designs sont repris ; les mises en page très complexes peuvent différer légèrement du PDF, qui reste la référence visuelle.',
  ]),
  HelpChapter('Sauvegarde et synchronisation', [
    'Ouvrez « Sauvegarde et synchronisation » dans le Navigateur. « Créer une sauvegarde » produit un fichier .studiobackup avec tous vos documents, images, cachets, signatures, en-têtes et modèles. Votre mot de passe n’y est jamais inclus. Une copie automatique est aussi faite chaque jour sur l’appareil.',
    'Restaurer : « Fusionner » (recommandé) garde la version la plus récente de chaque document sans rien perdre ; « Tout remplacer » fait d’abord une copie de sécurité.',
    'Synchroniser Android et Windows : soit par fichier (Envoyer sur un appareil, Recevoir sur l’autre), soit par un dossier partagé OneDrive, Google Drive ou Dropbox. Si le même document a été modifié sur les deux appareils, les deux versions sont gardées : l’une dans le document, l’autre dans une copie « conflit ».',
    'Aucun service cloud n’est activé : rien n’est envoyé sur Internet sans votre accord.',
  ]),
  HelpChapter('Raccourcis clavier', [
    'La liste complète est dans Paramètres ▸ Raccourcis. Sous Windows, Ctrl ; sur Mac, Cmd.',
    'Général : Ctrl+N nouveau document · Ctrl+O mes documents · Maj+Ctrl+N bloc-notes · Maj+Ctrl+D tableau de bord · Ctrl+, paramètres · F1 mode d’emploi · Ctrl+F ou Ctrl+K recherche · Ctrl+W fermer l’onglet · Maj+Ctrl+W tout fermer · Ctrl+Tab onglet suivant · Ctrl+L verrouiller.',
    'Fenêtres : Alt+1 onglets · Alt+2 cascade · Alt+3 colonnes · Alt+4 mosaïque · Ctrl + / − / 0 zoom.',
    'Éditeur : Ctrl+S enregistrer · Ctrl+B gras · Ctrl+I italique · Ctrl+U souligné · Maj+Ctrl+L/E/R/J alignements · Ctrl+Entrée saut de page · Maj+Ctrl+8 puces · Maj+Ctrl+7 numérotation.',
    'Éléments (images, cachets, signatures) : flèches pour déplacer l’élément sélectionné · Ctrl+D dupliquer · Suppr supprimer · Échap désélectionner · Maj+Ctrl+P panneau Calques.',
    'Double-clic sur la barre d’une fenêtre flottante : la remettre en onglet.',
  ]),
];

/// Regroupement des chapitres dans la liste du mode d'emploi.
const kHelpGroups = <(String, List<String>)>[
  ('Démarrer', ['Premiers pas en 10 minutes', 'Prise en main', "Organisation de l'écran", 'Fenêtres : onglets, cascade, colonnes, mosaïque', 'Recherche', 'Raccourcis clavier']),
  ('Créer des documents', ['Écrire un document', 'Créer un contrat pas à pas', 'Modèles, champs automatiques, assistant', 'Insérer et retoucher dans l’éditeur', 'Ouvrir un contrat Word, PDF ou texte', 'Factures, bons de livraison et virements']),
  ('Personnaliser', ['Images, logos, arrière-plans, filigranes', 'En-têtes, pieds de page et marges', 'Atelier de cachets', 'Atelier de signatures', 'Affichage : thèmes, zoom, densité']),
  ('Gérer et protéger', ['Documents : classer, corbeille, brouillons', 'Tableau de bord', 'Bloc-notes', 'Clients et partenaires', 'Registre des contrats', 'Comparer deux versions', 'Contrôle avant export', 'Exporter et imprimer', 'Sauvegarde et synchronisation', 'Sécurité : identifiant, mot de passe, empreinte']),
  ('Aide', ['Questions fréquentes']),
];

/// Nom du groupe d'un chapitre, ou null s'il n'est dans aucun groupe.
String? helpGroupOf(String title) {
  for (final g in kHelpGroups) {
    if (g.$2.contains(title)) return g.$1;
  }
  return null;
}
