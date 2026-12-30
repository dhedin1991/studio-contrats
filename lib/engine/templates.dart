import 'design.dart';
import 'model.dart';

/// Catalogue de modèles rédigés pour l'application (textes originaux).
/// Ce sont des BASES DE RÉDACTION : à vérifier et adapter à la législation applicable.

const kTemplateDisclaimer =
    'Base de rédaction à vérifier et à adapter à la législation applicable ; elle ne remplace pas un conseil juridique.';

/// Mention placée en tête de chaque contrat créé depuis un modèle. Le contrôle avant exportation
/// prévient tant qu'elle n'est pas supprimée.
const kDraftNoteMarker = 'NOTE À SUPPRIMER AVANT ENVOI';
const kDraftNote =
    '$kDraftNoteMarker — Base de rédaction non validée par un juriste : faites-la relire par un avocat, un notaire ou un juriste avant tout usage réel, puis supprimez cette note.';

const kTemplateCategories = <String, String>{
  'financement': 'Contrats de financement',
  'pret': 'Contrats de prêt',
  'travail': 'Contrats de travail',
  'donation': 'Donations et libéralités',
  'commercial': 'Contrats commerciaux',
  'partenariat': 'Contrats de partenariat',
  'prestation': 'Prestations de services',
  'accord': 'Accords et conventions',
  'administratif': 'Documents administratifs',
  'courrier': 'Courriers professionnels',
  'perso': 'Documents personnalisés',
};

/// Champs usuels proposés à l'insertion.
const kStandardFields = <String, String>{
  'nom_client': 'Nom du client',
  'entreprise': "Nom de l'entreprise",
  'adresse': 'Adresse',
  'date': 'Date',
  'lieu': 'Lieu',
  'montant': 'Montant',
  'duree': 'Durée',
  'numero_contrat': 'Numéro de contrat',
  'reference': 'Référence du document',
  'partie_1': 'Première partie',
  'partie_2': 'Seconde partie',
  'adresse_partie_1': 'Adresse de la première partie',
  'adresse_partie_2': 'Adresse de la seconde partie',
  'date_debut': 'Date de début',
  'pays': 'Pays',
  'objet': 'Objet',
  'telephone': 'Téléphone',
  'email': 'E-mail',
};

enum TemplateKind { contract, letter, document }

class Article {
  const Article(this.title, this.text);
  final String title;
  final String text;
}

class TemplateDef {
  const TemplateDef(this.id, this.category, this.title, this.description,
      {this.kind = TemplateKind.contract,
      this.roles = const [],
      this.articles = const [],
      this.clauses = const [],
      this.paragraphs = const [],
      this.subject = ''});

  final String id;
  final String category;
  final String title;
  final String description;
  final TemplateKind kind;

  /// Libellés des parties (contrats) : « le Prêteur », « l'Emprunteur »…
  final List<String> roles;

  /// Articles propres au contrat.
  final List<Article> articles;

  /// Clauses communes (voir [kClauses]) ajoutées après les articles propres.
  final List<String> clauses;

  /// Corps libre (courriers et documents).
  final List<String> paragraphs;
  final String subject;
}

/// Clauses réutilisables.
const kClauses = <String, Article>{
  'duree': Article('Durée', 'Le présent contrat prend effet le {{date_debut}} pour une durée de {{duree}}. Il peut être renouvelé par accord écrit des parties.'),
  'resiliation': Article('Résiliation', 'Chaque partie peut résilier le contrat en cas de manquement grave de l’autre partie à ses obligations, après mise en demeure restée sans effet pendant quinze (15) jours. La résiliation est notifiée par écrit.'),
  'confidentialite': Article('Confidentialité', 'Les parties s’engagent à garder confidentielles les informations échangées dans le cadre du contrat et à ne les utiliser que pour son exécution. Cette obligation subsiste après la fin du contrat.'),
  'force_majeure': Article('Force majeure', 'Aucune partie n’est responsable d’un manquement dû à un événement de force majeure : événement imprévisible, irrésistible et extérieur à sa volonté. La partie concernée informe l’autre sans délai.'),
  'paiement': Article('Prix et paiement', 'Le prix est fixé à {{montant}}. Il est payable selon les modalités convenues entre les parties. Tout retard de paiement ouvre droit à des pénalités au taux légal en vigueur.'),
  'propriete': Article('Propriété intellectuelle', 'Chaque partie conserve la propriété de ses droits antérieurs. Les droits sur les livrables sont transférés à {{partie_2}} après paiement intégral du prix, sauf stipulation contraire.'),
  'donnees': Article('Protection des données', 'Les parties respectent la réglementation applicable à la protection des données personnelles et ne traitent les données reçues que pour l’exécution du contrat.'),
  'modification': Article('Modification', 'Toute modification du présent contrat fait l’objet d’un avenant écrit signé par les deux parties.'),
  'integralite': Article('Intégralité', 'Le présent contrat exprime l’intégralité de l’accord des parties et remplace tout accord, écrit ou oral, antérieur portant sur le même objet.'),
  'notification': Article('Notifications', 'Toute notification est faite par écrit, remise en main propre contre décharge, ou envoyée par lettre recommandée ou par e-mail avec accusé de réception, aux adresses indiquées en tête du contrat.'),
  'litiges': Article('Litiges et droit applicable', 'Le contrat est régi par le droit en vigueur en {{pays}}. En cas de différend, les parties recherchent d’abord une solution amiable ; à défaut, le litige est porté devant la juridiction compétente.'),
  'exemplaires': Article('Exemplaires', 'Le contrat est établi en deux exemplaires originaux, un pour chaque partie.'),
};

const kCommonClauses = ['modification', 'integralite', 'notification', 'litiges'];

const kTemplates = <TemplateDef>[
  // ---------------------------------------------------------------- prêt
  TemplateDef('pret-particuliers', 'pret', 'Contrat de prêt entre particuliers',
      'Prêt d’une somme d’argent sans intérêts, remboursable à échéance.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur remet à l’Emprunteur, qui le reconnaît, la somme de {{montant}} ({{montant_en_lettres}}) à titre de prêt.'),
        Article('Remboursement', 'L’Emprunteur rembourse la somme prêtée au plus tard le {{date_echeance}}, en une ou plusieurs fois, par le moyen de paiement convenu.'),
        Article('Absence d’intérêts', 'Le prêt est consenti sans intérêts.'),
        Article('Remboursement anticipé', 'L’Emprunteur peut rembourser tout ou partie du prêt avant l’échéance, sans frais.'),
        Article('Défaut de paiement', 'À défaut de remboursement à l’échéance, des intérêts de retard au taux légal courent de plein droit jusqu’au paiement complet.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-interets', 'pret', 'Contrat de prêt avec intérêts',
      'Prêt d’argent avec taux d’intérêt et échéancier mensuel.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur consent à l’Emprunteur un prêt d’un montant de {{montant}} ({{montant_en_lettres}}).'),
        Article('Taux d’intérêt', 'Le prêt porte intérêt au taux annuel de {{taux_interet}} %, calculé sur le capital restant dû.'),
        Article('Remboursement', 'L’Emprunteur rembourse le prêt en {{nombre_echeances}} échéances mensuelles de {{montant_echeance}}, la première étant exigible le {{date_debut}}.'),
        Article('Remboursement anticipé', 'Le remboursement anticipé, total ou partiel, est possible à tout moment ; les intérêts cessent de courir sur la part remboursée.'),
        Article('Déchéance du terme', 'Le non-paiement d’une échéance à son terme, quinze (15) jours après mise en demeure, rend immédiatement exigible la totalité des sommes restant dues.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-garantie', 'pret', 'Contrat de prêt avec garantie',
      'Prêt assorti d’une garantie fournie par l’emprunteur.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur consent à l’Emprunteur un prêt de {{montant}} ({{montant_en_lettres}}), remboursable le {{date_echeance}}.'),
        Article('Garantie', 'Pour garantir le remboursement, l’Emprunteur constitue la garantie suivante : {{garantie}}. La garantie est maintenue jusqu’au paiement intégral.'),
        Article('Intérêts', 'Le prêt porte intérêt au taux annuel de {{taux_interet}} %.'),
        Article('Obligations de l’Emprunteur', 'L’Emprunteur s’engage à conserver le bien donné en garantie en bon état et à informer le Prêteur de tout événement pouvant en affecter la valeur.'),
        Article('Réalisation de la garantie', 'À défaut de paiement à l’échéance, après mise en demeure restée sans effet pendant quinze (15) jours, le Prêteur peut faire valoir ses droits sur la garantie dans les conditions prévues par la loi.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('reconnaissance-dette', 'pret', 'Reconnaissance de dette',
      'Acte par lequel une personne reconnaît devoir une somme à une autre.',
      roles: ['le Créancier', 'le Débiteur'],
      articles: [
        Article('Reconnaissance', 'Le Débiteur reconnaît devoir au Créancier la somme de {{montant}}, en toutes lettres : {{montant_en_lettres}}.'),
        Article('Origine de la dette', '{{origine_dette}}'),
        Article('Modalités de remboursement', 'La somme est remboursable le {{date_echeance}}, ou selon l’échéancier suivant : {{echeancier}}.'),
        Article('Intérêts', 'La dette est productive d’intérêts au taux de {{taux_interet}} % l’an. En l’absence de taux indiqué, aucun intérêt conventionnel n’est dû.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('echeancier', 'pret', 'Échéancier de remboursement',
      'Tableau des échéances d’un remboursement.', kind: TemplateKind.document,
      paragraphs: [
        '@h:Échéancier de remboursement',
        'Référence : {{reference}} — Débiteur : {{partie_2}} — Créancier : {{partie_1}}',
        'Montant total à rembourser : {{montant}}',
        '@t:N°|Date d’échéance|Montant|Observations',
        '@r:1| | | ',
        '@r:2| | | ',
        '@r:3| | | ',
        '@r:4| | | ',
        'Fait à {{lieu}}, le {{date}}.',
      ]),
  // ---------------------------------------------------------------- financement
  TemplateDef('financement-projet', 'financement', 'Contrat de financement de projet',
      'Financement d’un projet par un investisseur, avec modalités de retour sur investissement.',
      roles: ['le Financeur', 'le Porteur de projet'],
      articles: [
        Article('Objet', 'Le Financeur apporte au Porteur de projet un financement de {{montant}} ({{montant_en_lettres}}) destiné exclusivement à la réalisation du projet suivant : {{objet}}.'),
        Article('Mise à disposition des fonds', 'Les fonds sont versés le {{date_versement}} par virement ou tout autre moyen convenu, contre remise d’un reçu.'),
        Article('Utilisation des fonds', 'Le Porteur de projet utilise les fonds uniquement pour le projet et tient à la disposition du Financeur les justificatifs de dépenses.'),
        Article('Rémunération du financement', 'Le Financeur perçoit {{remuneration}} selon le calendrier suivant : {{calendrier}}.'),
        Article('Suivi du projet', 'Le Porteur de projet remet au Financeur un point d’avancement {{frequence_suivi}} et l’informe sans délai de toute difficulté significative.'),
        Article('Remboursement en cas d’abandon', 'Si le projet est abandonné, le Porteur de projet restitue au Financeur les sommes non utilisées dans un délai de trente (30) jours.'),
      ],
      clauses: ['duree', 'confidentialite', 'resiliation', 'force_majeure', ...kCommonClauses, 'exemplaires']),
  TemplateDef('cautionnement', 'financement', 'Acte de cautionnement',
      'Engagement d’une personne de payer la dette d’un tiers s’il ne paie pas.',
      roles: ['le Créancier', 'la Caution'],
      articles: [
        Article('Engagement', 'La Caution se porte caution des engagements de {{debiteur}} envers le Créancier, à hauteur de {{montant}}, au titre de {{dette}}.'),
        Article('Durée', 'Le cautionnement est consenti pour une durée de {{duree}} à compter de la signature.'),
        Article('Mise en jeu', 'Le Créancier peut appeler la Caution après avoir mis en demeure le débiteur principal, sans effet pendant quinze (15) jours.'),
        Article('Information', 'Le Créancier informe la Caution de tout incident de paiement dans un délai raisonnable.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('avance-tresorerie', 'financement', 'Contrat d’avance de trésorerie',
      'Avance de fonds à une entreprise pour couvrir un besoin de trésorerie.',
      roles: ['l’Avançant', 'l’Entreprise'],
      articles: [
        Article('Objet', 'L’Avançant met à disposition de l’Entreprise une avance de {{montant}} ({{montant_en_lettres}}) pour couvrir son besoin de trésorerie.'),
        Article('Remboursement', 'L’avance est remboursée en une fois le {{date_echeance}}.'),
        Article('Frais', 'L’avance donne lieu au paiement de frais de {{frais}}.'),
        Article('Déclarations', 'L’Entreprise déclare être en mesure de rembourser l’avance à l’échéance.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- travail
  TemplateDef('cdi', 'travail', 'Contrat de travail à durée indéterminée',
      'Embauche d’un salarié sans limitation de durée.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Engagement', 'Le Salarié est engagé en qualité de {{poste}}, à compter du {{date_debut}}, pour une durée indéterminée.'),
        Article('Période d’essai', 'Le contrat comporte une période d’essai de {{periode_essai}}, renouvelable dans les conditions prévues par la réglementation applicable.'),
        Article('Fonctions', 'Le Salarié exerce les fonctions suivantes : {{missions}}. Il se conforme aux instructions de l’Employeur dans le cadre de ces fonctions.'),
        Article('Lieu et horaires de travail', 'Le lieu de travail est situé à {{lieu_travail}}. La durée du travail est de {{horaires}}.'),
        Article('Rémunération', 'Le Salarié perçoit une rémunération mensuelle brute de {{montant}}, versée à la fin de chaque mois.'),
        Article('Congés', 'Le Salarié bénéficie des congés payés prévus par la réglementation et les usages applicables à l’entreprise.'),
        Article('Confidentialité', 'Le Salarié s’engage à ne pas divulguer les informations confidentielles de l’entreprise, pendant et après le contrat.'),
        Article('Rupture', 'Chaque partie peut rompre le contrat dans le respect des délais de préavis et des formes prévus par la réglementation applicable.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('cdd', 'travail', 'Contrat de travail à durée déterminée',
      'Embauche d’un salarié pour une durée et un motif déterminés.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Engagement et motif', 'Le Salarié est engagé en qualité de {{poste}} pour le motif suivant : {{motif}}.'),
        Article('Durée', 'Le contrat est conclu du {{date_debut}} au {{date_fin}}.'),
        Article('Fonctions', 'Le Salarié exerce les fonctions suivantes : {{missions}}.'),
        Article('Rémunération', 'La rémunération mensuelle brute est de {{montant}}.'),
        Article('Lieu et horaires', 'Le lieu de travail est situé à {{lieu_travail}}. La durée du travail est de {{horaires}}.'),
        Article('Fin du contrat', 'Le contrat prend fin à son terme, sans préavis, sauf renouvellement ou rupture dans les cas prévus par la réglementation applicable.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('stage', 'travail', 'Convention de stage',
      'Accueil d’un stagiaire dans l’entreprise.',
      roles: ['l’Entreprise d’accueil', 'le Stagiaire'],
      articles: [
        Article('Objet', 'L’Entreprise accueille le Stagiaire du {{date_debut}} au {{date_fin}} pour un stage portant sur : {{missions}}.'),
        Article('Encadrement', 'Le Stagiaire est encadré par {{tuteur}}, qui assure son suivi et l’évaluation du stage.'),
        Article('Gratification', 'Le Stagiaire perçoit une gratification mensuelle de {{montant}}, le cas échéant.'),
        Article('Horaires', 'Le Stagiaire travaille selon les horaires suivants : {{horaires}}.'),
        Article('Obligations', 'Le Stagiaire respecte le règlement intérieur de l’entreprise et la confidentialité des informations dont il a connaissance.'),
        Article('Attestation', 'À l’issue du stage, l’Entreprise remet au Stagiaire une attestation précisant la durée et les missions effectuées.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('avenant-travail', 'travail', 'Avenant au contrat de travail',
      'Modification d’un élément du contrat de travail.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Rappel', 'Les parties sont liées par un contrat de travail en date du {{date_contrat}}.'),
        Article('Modification', 'À compter du {{date_debut}}, il est convenu de modifier l’élément suivant : {{modification}}.'),
        Article('Autres dispositions', 'Les autres clauses du contrat de travail restent inchangées.'),
      ],
      clauses: ['exemplaires']),
  TemplateDef('attestation-travail', 'travail', 'Attestation de travail', 'Atteste qu’une personne est employée dans l’entreprise.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Attestation de travail',
        'Je soussigné(e) {{signataire}}, {{fonction_signataire}} de {{entreprise}}, atteste que {{nom_client}} est employé(e) dans notre entreprise en qualité de {{poste}} depuis le {{date_debut}}.',
        'La présente attestation est délivrée à l’intéressé(e) pour servir et valoir ce que de droit.',
        'Fait à {{lieu}}, le {{date}}.',
        '@s:{{signataire}}',
      ]),
  TemplateDef('certificat-travail', 'travail', 'Certificat de travail', 'Remis au salarié à la fin du contrat.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Certificat de travail',
        'Je soussigné(e) {{signataire}}, {{fonction_signataire}} de {{entreprise}}, certifie que {{nom_client}} a été employé(e) dans notre entreprise du {{date_debut}} au {{date_fin}} en qualité de {{poste}}.',
        'L’intéressé(e) nous quitte libre de tout engagement.',
        'Fait à {{lieu}}, le {{date}}.',
        '@s:{{signataire}}',
      ]),
  // ---------------------------------------------------------------- commercial
  TemplateDef('vente', 'commercial', 'Contrat de vente',
      'Vente d’un bien entre un vendeur et un acheteur.',
      roles: ['le Vendeur', 'l’Acheteur'],
      articles: [
        Article('Objet', 'Le Vendeur vend à l’Acheteur, qui l’accepte, le bien suivant : {{objet}}.'),
        Article('Prix', 'La vente est conclue moyennant le prix de {{montant}}, payable {{modalites_paiement}}.'),
        Article('Livraison', 'Le bien est livré le {{date_livraison}} à l’adresse suivante : {{lieu_livraison}}. Les risques sont transférés à l’Acheteur à la livraison.'),
        Article('Garantie', 'Le Vendeur garantit que le bien est libre de toute charge et conforme à sa description. Il répond des défauts cachés dans les conditions prévues par la loi.'),
        Article('Transfert de propriété', 'La propriété du bien est transférée à l’Acheteur après paiement intégral du prix.'),
      ],
      clauses: ['force_majeure', ...kCommonClauses, 'exemplaires']),
  TemplateDef('vente-vehicule', 'commercial', 'Contrat de vente de véhicule',
      'Vente d’un véhicule d’occasion.',
      roles: ['le Vendeur', 'l’Acheteur'],
      articles: [
        Article('Véhicule', 'Marque et modèle : {{marque_modele}} ; immatriculation : {{immatriculation}} ; numéro de série : {{numero_serie}} ; kilométrage au compteur : {{kilometrage}} ; mise en circulation : {{date_circulation}}.'),
        Article('Prix', 'La vente est conclue pour {{montant}}, payable {{modalites_paiement}}.'),
        Article('État du véhicule', 'L’Acheteur reconnaît avoir examiné le véhicule et l’accepte dans son état actuel, tel que décrit : {{etat_vehicule}}.'),
        Article('Remise des documents', 'Le Vendeur remet à l’Acheteur les documents du véhicule ainsi que les clés à la signature.'),
        Article('Garantie', 'Le Vendeur déclare que le véhicule est sa propriété, qu’il n’est grevé d’aucun gage et qu’il n’a pas connaissance de vice caché.'),
        Article('Transfert', 'Le transfert de propriété et des risques intervient à la remise du véhicule, après paiement. L’Acheteur fait le nécessaire pour la mise à son nom.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('bon-commande', 'commercial', 'Bon de commande', 'Commande de produits ou services.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Bon de commande n° {{numero_contrat}}',
        'Date : {{date}} — Fournisseur : {{partie_1}} — Client : {{partie_2}}',
        '@t:Désignation|Quantité|Prix unitaire|Total',
        '@r: | | | ',
        '@r: | | | ',
        '@r: | | | ',
        'Total à payer : {{montant}}. Conditions de paiement : {{modalites_paiement}}.',
        'Livraison prévue le {{date_livraison}}.',
        '@s:Bon pour accord — {{partie_2}}',
      ]),
  TemplateDef('distribution', 'commercial', 'Contrat de distribution',
      'Le fournisseur confie la distribution de ses produits à un distributeur.',
      roles: ['le Fournisseur', 'le Distributeur'],
      articles: [
        Article('Objet', 'Le Fournisseur confie au Distributeur la distribution des produits suivants : {{objet}}, sur le territoire de {{territoire}}.'),
        Article('Exclusivité', '{{exclusivite}}'),
        Article('Prix et conditions', 'Les produits sont facturés au Distributeur aux prix du tarif en vigueur, remis de {{remise}} %. Le règlement est effectué à {{delai_paiement}}.'),
        Article('Obligations du Distributeur', 'Le Distributeur promeut activement les produits, respecte l’image de marque du Fournisseur et lui transmet un compte rendu des ventes {{frequence_suivi}}.'),
        Article('Obligations du Fournisseur', 'Le Fournisseur livre les produits commandés, assure l’information technique nécessaire et garantit leur conformité.'),
      ],
      clauses: ['duree', 'resiliation', 'confidentialite', ...kCommonClauses, 'exemplaires']),
  TemplateDef('agent-commercial', 'commercial', 'Contrat d’agent commercial',
      'Un mandant confie à un agent la négociation de ventes en son nom.',
      roles: ['le Mandant', 'l’Agent'],
      articles: [
        Article('Mission', 'Le Mandant charge l’Agent de négocier, en son nom et pour son compte, la vente de ses produits ou services : {{objet}}, auprès de la clientèle de {{territoire}}.'),
        Article('Indépendance', 'L’Agent exerce son activité en toute indépendance, organise son travail comme il l’entend et supporte ses frais.'),
        Article('Commission', 'L’Agent perçoit une commission de {{taux_commission}} % sur le montant hors taxes des affaires conclues grâce à son intervention, payable à la fin de chaque mois.'),
        Article('Obligations de l’Agent', 'L’Agent exécute sa mission avec loyauté, rend compte régulièrement au Mandant et respecte ses instructions commerciales.'),
        Article('Obligations du Mandant', 'Le Mandant fournit à l’Agent la documentation nécessaire et l’informe des commandes conclues.'),
      ],
      clauses: ['duree', 'resiliation', 'confidentialite', ...kCommonClauses, 'exemplaires']),
  TemplateDef('bail-commercial', 'commercial', 'Contrat de location de local commercial',
      'Location d’un local à usage professionnel.',
      roles: ['le Bailleur', 'le Locataire'],
      articles: [
        Article('Objet', 'Le Bailleur donne en location au Locataire le local situé à {{adresse_local}}, d’une surface de {{surface}}, à usage de {{usage}}.'),
        Article('Durée', 'La location est consentie pour {{duree}} à compter du {{date_debut}}.'),
        Article('Loyer', 'Le loyer mensuel est de {{montant}}, payable d’avance le {{jour_paiement}} de chaque mois. Les charges sont {{charges}}.'),
        Article('Dépôt de garantie', 'Le Locataire verse un dépôt de garantie de {{depot_garantie}}, restitué à la fin de la location sous déduction des sommes éventuellement dues.'),
        Article('Obligations du Locataire', 'Le Locataire use du local en bon père de famille, l’entretient, souscrit une assurance et ne sous-loue pas sans accord écrit du Bailleur.'),
        Article('Obligations du Bailleur', 'Le Bailleur délivre le local en bon état d’usage et assure au Locataire la jouissance paisible des lieux.'),
        Article('État des lieux', 'Un état des lieux contradictoire est établi à l’entrée et à la sortie du Locataire.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('location-materiel', 'commercial', 'Contrat de location de matériel',
      'Location d’un équipement pour une durée déterminée.',
      roles: ['le Loueur', 'le Locataire'],
      articles: [
        Article('Objet', 'Le Loueur loue au Locataire le matériel suivant : {{objet}}, numéro de série {{numero_serie}}.'),
        Article('Durée', 'La location court du {{date_debut}} au {{date_fin}}.'),
        Article('Prix', 'Le prix de la location est de {{montant}}, payable {{modalites_paiement}}. Un dépôt de garantie de {{depot_garantie}} est versé à la remise du matériel.'),
        Article('Usage et entretien', 'Le Locataire utilise le matériel conformément à sa destination, ne le sous-loue pas et le restitue en bon état, usure normale exceptée.'),
        Article('Responsabilité', 'Le Locataire est responsable de la perte, du vol ou de la détérioration du matériel pendant la location.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- partenariat
  TemplateDef('partenariat', 'partenariat', 'Contrat de partenariat commercial',
      'Deux entreprises s’associent pour mener une activité commune.',
      roles: ['la Première partie', 'la Seconde partie'],
      articles: [
        Article('Objet', 'Les parties conviennent de coopérer pour : {{objet}}.'),
        Article('Apports', 'La Première partie apporte : {{apport_1}}. La Seconde partie apporte : {{apport_2}}.'),
        Article('Répartition des résultats', 'Les recettes et les charges de l’activité commune sont réparties comme suit : {{repartition}}.'),
        Article('Gouvernance', 'Les décisions importantes sont prises d’un commun accord. Les parties se réunissent {{frequence_suivi}} pour faire le point.'),
        Article('Non-exclusivité', 'Sauf stipulation contraire, chaque partie reste libre d’exercer d’autres activités.'),
      ],
      clauses: ['duree', 'confidentialite', 'propriete', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('nda', 'partenariat', 'Accord de confidentialité',
      'Engagement réciproque de ne pas divulguer des informations échangées.',
      roles: ['la Première partie', 'la Seconde partie'],
      articles: [
        Article('Objet', 'Les parties échangent des informations confidentielles dans le cadre de : {{objet}}.'),
        Article('Informations confidentielles', 'Sont confidentielles toutes les informations, quelle que soit leur forme, communiquées par l’une des parties à l’autre et signalées comme confidentielles ou qui le sont par nature.'),
        Article('Engagements', 'Chaque partie s’engage à garder ces informations secrètes, à ne pas les divulguer à des tiers, à ne les utiliser que pour l’objet ci-dessus et à restreindre l’accès à ceux qui en ont besoin.'),
        Article('Exceptions', 'Ne sont pas confidentielles les informations tombées dans le domaine public sans faute de la partie qui les reçoit, ou déjà connues d’elle de façon licite.'),
        Article('Durée', 'L’obligation de confidentialité court pendant {{duree}} à compter de la date de signature.'),
        Article('Restitution', 'À la demande de la partie qui les a communiquées, les informations et leurs copies sont restituées ou détruites.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('protocole-accord', 'partenariat', 'Protocole d’accord',
      'Fixe les grandes lignes d’une collaboration avant le contrat définitif.',
      roles: ['la Première partie', 'la Seconde partie'],
      articles: [
        Article('Contexte', 'Les parties souhaitent collaborer dans le domaine suivant : {{objet}}.'),
        Article('Principes convenus', 'Les parties s’accordent sur les principes suivants : {{principes}}.'),
        Article('Calendrier', 'Les parties s’engagent à négocier de bonne foi et à conclure un contrat définitif avant le {{date_echeance}}.'),
        Article('Portée', 'Le présent protocole exprime l’intention des parties ; seules les clauses de confidentialité ont force obligatoire jusqu’à la signature du contrat définitif.'),
      ],
      clauses: ['confidentialite', 'litiges', 'exemplaires']),
  TemplateDef('pacte-associes', 'partenariat', 'Pacte d’associés simplifié',
      'Règles de fonctionnement entre associés d’une société.',
      roles: ['le Premier associé', 'le Second associé'],
      articles: [
        Article('Objet', 'Les associés fixent les règles de fonctionnement de la société {{entreprise}}.'),
        Article('Répartition du capital', 'Le capital est réparti ainsi : {{repartition_capital}}.'),
        Article('Décisions', 'Les décisions stratégiques sont prises à la majorité de {{majorite}} des parts.'),
        Article('Cession de parts', 'Tout associé qui souhaite céder ses parts les propose d’abord aux autres associés, qui disposent de trente (30) jours pour les acquérir.'),
        Article('Départ d’un associé', 'En cas de départ, les parts de l’associé sortant sont rachetées à leur valeur déterminée d’un commun accord ou par expert.'),
      ],
      clauses: ['confidentialite', ...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- prestation
  TemplateDef('prestation', 'prestation', 'Contrat de prestation de services',
      'Un prestataire réalise une mission pour un client.',
      roles: ['le Client', 'le Prestataire'],
      articles: [
        Article('Objet', 'Le Prestataire réalise pour le Client la mission suivante : {{objet}}.'),
        Article('Modalités d’exécution', 'Le Prestataire exécute la mission en toute indépendance, avec les moyens qu’il juge appropriés, dans le respect des règles de l’art et du calendrier convenu : {{calendrier}}.'),
        Article('Obligations du Client', 'Le Client fournit au Prestataire les informations et accès nécessaires et valide les livrables dans un délai de {{delai_validation}}.'),
        Article('Responsabilité', 'Le Prestataire est tenu d’une obligation de moyens. Sa responsabilité est limitée aux dommages directs et plafonnée au prix de la mission.'),
      ],
      clauses: ['paiement', 'duree', 'confidentialite', 'propriete', 'resiliation', 'force_majeure', ...kCommonClauses, 'exemplaires']),
  TemplateDef('sous-traitance', 'prestation', 'Contrat de sous-traitance',
      'Une entreprise confie une partie d’un marché à un sous-traitant.',
      roles: ['le Donneur d’ordre', 'le Sous-traitant'],
      articles: [
        Article('Objet', 'Le Donneur d’ordre confie au Sous-traitant l’exécution de : {{objet}}, dans le cadre du marché {{reference}}.'),
        Article('Qualité et délais', 'Le Sous-traitant réalise les travaux conformément au cahier des charges, aux délais ({{calendrier}}) et aux règles de l’art.'),
        Article('Prix', 'Le prix de la sous-traitance est de {{montant}}, payable à {{delai_paiement}} après réception des travaux.'),
        Article('Responsabilité et assurance', 'Le Sous-traitant répond de ses travaux et justifie d’une assurance couvrant sa responsabilité.'),
        Article('Sous-traitance en chaîne', 'Le Sous-traitant ne peut sous-traiter à son tour sans l’accord écrit du Donneur d’ordre.'),
      ],
      clauses: ['confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('freelance', 'prestation', 'Contrat de consultant indépendant',
      'Mission d’un consultant à la journée ou au forfait.',
      roles: ['le Client', 'le Consultant'],
      articles: [
        Article('Mission', 'Le Consultant intervient pour le Client sur : {{objet}}.'),
        Article('Rémunération', 'Le Consultant est rémunéré {{taux_journalier}} par jour de travail effectif, pour un maximum de {{nombre_jours}} jours.'),
        Article('Indépendance', 'Le Consultant n’est pas lié au Client par un lien de subordination ; il fixe ses horaires et utilise ses propres moyens.'),
        Article('Rapports', 'Le Consultant rend compte de l’avancement de sa mission {{frequence_suivi}}.'),
      ],
      clauses: ['duree', 'confidentialite', 'propriete', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('maintenance', 'prestation', 'Contrat de maintenance',
      'Entretien régulier d’un équipement ou d’un système.',
      roles: ['le Client', 'le Prestataire'],
      articles: [
        Article('Objet', 'Le Prestataire assure la maintenance de : {{objet}}.'),
        Article('Prestations', 'La maintenance comprend : {{prestations}}. Les interventions ont lieu {{frequence_suivi}}.'),
        Article('Délai d’intervention', 'En cas de panne signalée, le Prestataire intervient dans un délai de {{delai_intervention}}.'),
        Article('Redevance', 'Le Client verse au Prestataire une redevance de {{montant}} {{periodicite}}.'),
        Article('Exclusions', 'Sont exclus de la maintenance les dommages dus à une mauvaise utilisation ou à une intervention d’un tiers non autorisé.'),
      ],
      clauses: ['duree', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('developpement-web', 'prestation', 'Contrat de développement de site ou d’application',
      'Création d’un site web ou d’une application sur cahier des charges.',
      roles: ['le Client', 'le Développeur'],
      articles: [
        Article('Objet', 'Le Développeur réalise pour le Client : {{objet}}, conformément au cahier des charges annexé.'),
        Article('Livrables et calendrier', 'Les livrables sont remis selon le calendrier suivant : {{calendrier}}. Le Client dispose de {{delai_validation}} pour tester et valider chaque livrable.'),
        Article('Prix', 'Le prix du développement est de {{montant}}, payable {{modalites_paiement}}.'),
        Article('Hébergement et maintenance', 'Sauf accord contraire, l’hébergement et la maintenance après livraison font l’objet d’un contrat distinct.'),
        Article('Garantie', 'Le Développeur corrige gratuitement les anomalies signalées pendant {{duree_garantie}} après la livraison.'),
      ],
      clauses: ['propriete', 'confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- accords
  TemplateDef('convention-partenariat', 'accord', 'Convention de partenariat',
      'Cadre de coopération entre deux organisations.',
      roles: ['la Première organisation', 'la Seconde organisation'],
      articles: [
        Article('Objet', 'La présente convention définit les conditions de la coopération entre les parties pour : {{objet}}.'),
        Article('Engagements de la Première organisation', '{{engagements_1}}'),
        Article('Engagements de la Seconde organisation', '{{engagements_2}}'),
        Article('Suivi', 'Un comité composé de représentants des deux parties se réunit {{frequence_suivi}} pour évaluer la coopération.'),
      ],
      clauses: ['duree', 'confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('accord-paiement', 'accord', 'Accord amiable de paiement',
      'Les parties conviennent d’un paiement échelonné d’une dette.',
      roles: ['le Créancier', 'le Débiteur'],
      articles: [
        Article('Dette', 'Le Débiteur reconnaît devoir au Créancier la somme de {{montant}} ({{montant_en_lettres}}) au titre de {{origine_dette}}.'),
        Article('Échelonnement', 'Le Débiteur paie cette somme en {{nombre_echeances}} versements de {{montant_echeance}}, le premier le {{date_debut}}, puis le même jour de chaque mois.'),
        Article('Défaut', 'En cas de retard de plus de quinze (15) jours sur une échéance, la totalité du solde devient immédiatement exigible.'),
        Article('Renonciation', 'Sous réserve du respect du présent accord, le Créancier renonce à toute action en recouvrement.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('resiliation-amiable', 'accord', 'Accord de résiliation amiable',
      'Les parties mettent fin d’un commun accord à un contrat.',
      roles: ['la Première partie', 'la Seconde partie'],
      articles: [
        Article('Contrat concerné', 'Les parties ont conclu le {{date_contrat}} un contrat portant sur : {{objet}}.'),
        Article('Résiliation', 'Les parties décident de mettre fin au contrat d’un commun accord à compter du {{date_fin}}.'),
        Article('Conséquences', 'Chaque partie restitue à l’autre les biens et documents qu’elle détient. Les sommes dues à la date de fin sont réglées dans un délai de {{delai_paiement}}.'),
        Article('Renonciation', 'Sous réserve de l’exécution du présent accord, les parties renoncent à toute réclamation l’une envers l’autre au titre du contrat.'),
      ],
      clauses: ['confidentialite', 'litiges', 'exemplaires']),
  TemplateDef('convention-honoraires', 'accord', 'Convention d’honoraires',
      'Fixe la rémunération d’un professionnel pour une mission.',
      roles: ['le Client', 'le Professionnel'],
      articles: [
        Article('Mission', 'Le Professionnel est chargé de : {{objet}}.'),
        Article('Honoraires', 'Les honoraires sont fixés à {{montant}}, selon les modalités suivantes : {{modalites_paiement}}.'),
        Article('Frais', 'Les frais et débours engagés pour la mission sont remboursés sur justificatifs.'),
        Article('Provision', 'Le Client verse une provision de {{provision}} à la signature.'),
      ],
      clauses: ['confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- administratif
  TemplateDef('attestation-honneur', 'administratif', 'Attestation sur l’honneur', 'Déclaration signée sur l’honneur.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Attestation sur l’honneur',
        'Je soussigné(e) {{nom_client}}, né(e) le {{date_naissance}} à {{lieu_naissance}}, demeurant à {{adresse}},',
        'atteste sur l’honneur que {{declaration}}.',
        'Je suis informé(e) que toute fausse déclaration m’expose aux sanctions prévues par la loi.',
        'Fait à {{lieu}}, le {{date}}, pour servir et valoir ce que de droit.',
        '@s:{{nom_client}}',
      ]),
  TemplateDef('procuration', 'administratif', 'Procuration', 'Donne pouvoir à une personne d’agir en son nom.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Procuration',
        'Je soussigné(e) {{partie_1}}, demeurant à {{adresse_partie_1}}, donne pouvoir à {{partie_2}}, demeurant à {{adresse_partie_2}},',
        'à l’effet de : {{objet}}.',
        'En conséquence, le mandataire peut signer tous documents, faire toutes déclarations et, plus généralement, accomplir tout ce qui est nécessaire à l’exécution de ce mandat.',
        'Cette procuration est valable jusqu’au {{date_fin}}.',
        'Fait à {{lieu}}, le {{date}}.',
        '@s:{{partie_1}} (mention « Bon pour pouvoir »)',
      ]),
  TemplateDef('decharge', 'administratif', 'Décharge', 'Reconnaît la remise d’un bien ou d’un document.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Décharge',
        'Je soussigné(e) {{nom_client}}, reconnais avoir reçu de {{entreprise}} : {{objet}}.',
        'Je donne en conséquence décharge pour cette remise.',
        'Fait à {{lieu}}, le {{date}}.',
        '@s:{{nom_client}}',
      ]),
  TemplateDef('recu-paiement', 'administratif', 'Reçu de paiement', 'Justifie un paiement reçu.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Reçu n° {{numero_contrat}}',
        'Je soussigné(e) {{signataire}}, représentant {{entreprise}}, reconnais avoir reçu de {{nom_client}} la somme de {{montant}}, en toutes lettres : {{montant_en_lettres}}.',
        'Objet du paiement : {{objet}}. Mode de paiement : {{modalites_paiement}}.',
        'Fait à {{lieu}}, le {{date}}.',
        '@s:{{signataire}}',
      ]),
  TemplateDef('devis', 'administratif', 'Devis', 'Proposition de prix détaillée.', kind: TemplateKind.document,
      paragraphs: [
        '@h:Devis n° {{numero_contrat}}',
        'Date : {{date}} — Valable jusqu’au {{date_fin}}',
        'Client : {{nom_client}} — {{adresse}}',
        '@t:Désignation|Quantité|Prix unitaire|Total',
        '@r: | | | ',
        '@r: | | | ',
        '@r: | | | ',
        'Montant total : {{montant}}. Conditions de règlement : {{modalites_paiement}}.',
        '@s:Bon pour accord — {{nom_client}}',
      ]),
  TemplateDef('facture', 'administratif', 'Facture', 'Facture simple avec tableau.', kind: TemplateKind.document,
      paragraphs: [
        '@h:Facture n° {{numero_contrat}}',
        'Date : {{date}} — Échéance : {{date_echeance}}',
        'Émetteur : {{entreprise}} — {{adresse}}',
        'Client : {{nom_client}}',
        '@t:Désignation|Quantité|Prix unitaire|Total',
        '@r: | | | ',
        '@r: | | | ',
        '@r: | | | ',
        'Total à payer : {{montant}}.',
        'Règlement par {{modalites_paiement}}.',
      ]),
  TemplateDef('proces-verbal', 'administratif', 'Procès-verbal de réunion', 'Compte rendu officiel d’une réunion.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Procès-verbal de réunion',
        'Le {{date}}, à {{lieu}}, se sont réunis : {{participants}}.',
        '@h2:Ordre du jour',
        '{{ordre_du_jour}}',
        '@h2:Délibérations et décisions',
        '{{decisions}}',
        'La séance est levée à {{heure_fin}}. De tout ce qui précède, il a été dressé le présent procès-verbal.',
        '@s:{{signataire}}',
      ]),
  TemplateDef('hebergement', 'administratif', 'Attestation d’hébergement', 'Atteste qu’une personne est hébergée.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:Attestation d’hébergement',
        'Je soussigné(e) {{partie_1}}, demeurant à {{adresse_partie_1}}, atteste héberger à mon domicile {{partie_2}} depuis le {{date_debut}}.',
        'Fait à {{lieu}}, le {{date}}, pour servir et valoir ce que de droit.',
        '@s:{{partie_1}}',
      ]),
  // ---------------------------------------------------------------- courriers
  TemplateDef('mise-en-demeure', 'courrier', 'Lettre de mise en demeure', 'Demande formelle d’exécuter une obligation.',
      kind: TemplateKind.letter, subject: 'Mise en demeure',
      paragraphs: [
        'Madame, Monsieur,',
        'Malgré nos précédentes demandes, je constate que vous n’avez pas exécuté l’obligation suivante : {{objet}}.',
        'Je vous mets donc en demeure de vous exécuter dans un délai de {{delai_validation}} à compter de la réception de la présente.',
        'À défaut, je me réserverai le droit d’engager toute procédure utile pour obtenir satisfaction, sans autre avis de ma part.',
        'Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  TemplateDef('relance-paiement', 'courrier', 'Lettre de relance de paiement', 'Rappelle une facture impayée.',
      kind: TemplateKind.letter, subject: 'Relance – facture n° {{numero_contrat}}',
      paragraphs: [
        'Madame, Monsieur,',
        'Sauf erreur de notre part, la facture n° {{numero_contrat}} d’un montant de {{montant}}, échue le {{date_echeance}}, n’a pas été réglée à ce jour.',
        'Nous vous remercions de bien vouloir procéder à son règlement dans les meilleurs délais. Si votre paiement a été effectué entre-temps, nous vous prions de ne pas tenir compte de ce courrier.',
        'Veuillez agréer, Madame, Monsieur, l’expression de nos salutations distinguées.',
      ]),
  TemplateDef('resiliation-courrier', 'courrier', 'Lettre de résiliation de contrat', 'Notifie la fin d’un contrat.',
      kind: TemplateKind.letter, subject: 'Résiliation du contrat n° {{numero_contrat}}',
      paragraphs: [
        'Madame, Monsieur,',
        'Par la présente, je vous informe de ma décision de résilier le contrat n° {{numero_contrat}} conclu le {{date_contrat}}, avec effet au {{date_fin}}, conformément à ses conditions.',
        'Je vous remercie de bien vouloir me confirmer la prise en compte de cette résiliation et de m’indiquer les éventuelles démarches à accomplir.',
        'Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  TemplateDef('reclamation', 'courrier', 'Courrier de réclamation', 'Signale un problème et demande une solution.',
      kind: TemplateKind.letter, subject: 'Réclamation',
      paragraphs: [
        'Madame, Monsieur,',
        'Je me permets de vous écrire au sujet de : {{objet}}.',
        'Les faits sont les suivants : {{faits}}.',
        'Je vous demande en conséquence de {{demande}} dans un délai de {{delai_validation}}.',
        'Je reste à votre disposition pour tout échange et vous prie d’agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  TemplateDef('demission', 'courrier', 'Lettre de démission', 'Notifie la fin du contrat par le salarié.',
      kind: TemplateKind.letter, subject: 'Démission',
      paragraphs: [
        'Madame, Monsieur,',
        'Je vous informe de ma décision de démissionner du poste de {{poste}} que j’occupe depuis le {{date_debut}}.',
        'Conformément à mon contrat, j’effectuerai mon préavis de {{duree}}, qui prendra fin le {{date_fin}}.',
        'Je reste disponible pour organiser la transmission de mes dossiers.',
        'Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  TemplateDef('recommandation', 'courrier', 'Lettre de recommandation', 'Recommande une personne.',
      kind: TemplateKind.letter, subject: 'Recommandation de {{nom_client}}',
      paragraphs: [
        'Madame, Monsieur,',
        'J’ai eu le plaisir de travailler avec {{nom_client}} en qualité de {{poste}} de {{date_debut}} à {{date_fin}}.',
        'Durant cette période, {{appreciation}}.',
        'C’est donc avec confiance que je le/la recommande pour tout poste correspondant à ses compétences.',
        'Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  TemplateDef('invitation', 'courrier', 'Lettre d’invitation', 'Invite à un événement ou une réunion.',
      kind: TemplateKind.letter, subject: 'Invitation – {{objet}}',
      paragraphs: [
        'Madame, Monsieur,',
        'Nous avons le plaisir de vous inviter à {{objet}}, qui aura lieu le {{date}} à {{lieu}}.',
        'Votre présence nous serait précieuse. Nous vous remercions de bien vouloir confirmer votre participation avant le {{date_echeance}}.',
        'Dans l’attente de vous accueillir, nous vous prions d’agréer, Madame, Monsieur, l’expression de nos salutations distinguées.',
      ]),
  TemplateDef('demande-conge', 'courrier', 'Demande de congé', 'Demande une période de congé.',
      kind: TemplateKind.letter, subject: 'Demande de congé',
      paragraphs: [
        'Madame, Monsieur,',
        'Je souhaiterais bénéficier d’un congé du {{date_debut}} au {{date_fin}} inclus.',
        'Je vous remercie de bien vouloir me faire connaître votre réponse et reste disponible pour organiser mon absence.',
        'Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
      ]),
  // ---------------------------------------------------------------- compléments (lot 2)
  TemplateDef('ligne-credit', 'financement', 'Contrat d’ouverture de ligne de crédit',
      'Plafond de crédit mis à disposition, utilisable par tirages successifs.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur met à la disposition de l’Emprunteur une ligne de crédit d’un plafond de {{montant}} ({{montant_en_lettres}}), utilisable par tirages successifs.'),
        Article('Tirages', 'Chaque tirage fait l’objet d’une demande écrite de l’Emprunteur précisant le montant souhaité. Le total des sommes dues ne peut jamais dépasser le plafond.'),
        Article('Intérêts', 'Les sommes utilisées portent intérêt au taux annuel de {{taux_interet}} %, calculé au prorata du temps d’utilisation.'),
        Article('Remboursement', 'Les sommes tirées sont remboursées selon les modalités suivantes : {{modalites_remboursement}}. La ligne est ouverte jusqu’au {{date_fin}}.'),
        Article('Exigibilité anticipée', 'Le Prêteur peut exiger le remboursement immédiat des sommes dues en cas de non-paiement d’une échéance après mise en demeure restée sans effet.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-honneur', 'financement', 'Prêt d’honneur à un créateur d’activité',
      'Prêt personnel sans intérêts accordé à un porteur de projet.',
      roles: ['le Prêteur', 'le Porteur de projet'],
      articles: [
        Article('Objet', 'Le Prêteur consent au Porteur de projet un prêt de {{montant}} ({{montant_en_lettres}}) destiné à financer le lancement de l’activité suivante : {{objet}}.'),
        Article('Conditions', 'Le prêt est accordé sans intérêts et sans garantie, à titre personnel. Il est versé le {{date_versement}}.'),
        Article('Différé et remboursement', 'Le remboursement débute après un différé de {{differe}} et s’effectue en {{nombre_echeances}} échéances de {{montant_echeance}}.'),
        Article('Information', 'Le Porteur de projet informe le Prêteur de l’avancement de son activité {{frequence_suivi}}.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('convention-investissement', 'financement', 'Convention d’investissement dans un projet',
      'Apport de fonds dans un projet avec partage des résultats.',
      roles: ['l’Investisseur', 'le Porteur du projet'],
      articles: [
        Article('Objet', 'L’Investisseur apporte la somme de {{montant}} ({{montant_en_lettres}}) au financement du projet suivant : {{objet}}.'),
        Article('Contrepartie', 'En contrepartie, l’Investisseur perçoit {{contrepartie}}.'),
        Article('Utilisation des fonds', 'Les fonds sont exclusivement affectés au projet. Le Porteur du projet tient une comptabilité claire et la communique à l’Investisseur sur demande.'),
        Article('Risque', 'L’Investisseur reconnaît que tout investissement comporte un risque de perte, y compris totale, du capital engagé.'),
        Article('Sortie', 'Les modalités de sortie de l’Investisseur sont les suivantes : {{modalites_sortie}}.'),
      ],
      clauses: ['duree', 'confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-usage', 'pret', 'Prêt à usage d’un bien (commodat)',
      'Prêt gratuit d’un bien, à restituer en bon état.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur remet gratuitement à l’Emprunteur le bien suivant : {{objet}}, pour l’usage suivant : {{usage}}.'),
        Article('Durée et restitution', 'Le prêt court du {{date_debut}} au {{date_fin}}. Le bien est restitué à cette date, ou plus tôt à la demande du Prêteur en cas de besoin urgent.'),
        Article('Obligations de l’Emprunteur', 'L’Emprunteur conserve le bien avec soin, l’utilise uniquement pour l’usage convenu, ne le prête pas à un tiers et en supporte les frais d’entretien courant.'),
        Article('Responsabilité', 'L’Emprunteur répond de la perte ou de la détérioration du bien, sauf usure normale ou cas de force majeure.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-familial', 'pret', 'Reconnaissance de prêt familial',
      'Prêt entre proches avec calendrier de remboursement souple.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur a remis à l’Emprunteur la somme de {{montant}} ({{montant_en_lettres}}), que celui-ci reconnaît avoir reçue à titre de prêt.'),
        Article('Remboursement', 'L’Emprunteur rembourse la somme par versements de {{montant_echeance}} le {{jour_paiement}} de chaque mois, jusqu’à remboursement complet.'),
        Article('Intérêts', 'Le prêt est consenti {{interets}}.'),
        Article('Report', 'En cas de difficulté, l’Emprunteur en informe le Prêteur à l’avance ; les parties peuvent convenir par écrit d’un report.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('prestation-conseil', 'prestation', 'Contrat de conseil et d’accompagnement',
      'Mission de conseil avec livrables, honoraires et suivi.',
      roles: ['le Consultant', 'le Client'],
      articles: [
        Article('Mission', 'Le Consultant accompagne le Client dans le domaine suivant : {{objet}}.'),
        Article('Livrables', 'Le Consultant remet au Client : {{livrables}}, selon le calendrier suivant : {{calendrier}}.'),
        Article('Honoraires', 'Les honoraires s’élèvent à {{montant}}, payables {{modalites_paiement}}.'),
        Article('Obligation de moyens', 'Le Consultant exécute sa mission avec diligence et compétence ; il est tenu d’une obligation de moyens et non de résultat.'),
        Article('Collaboration du Client', 'Le Client fournit en temps utile les informations et accès nécessaires à la mission.'),
      ],
      clauses: ['duree', 'confidentialite', 'propriete', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('prestation-formation', 'prestation', 'Contrat de formation professionnelle',
      'Formation dispensée à une entreprise ou à un particulier.',
      roles: ['le Formateur', 'le Client'],
      articles: [
        Article('Objet', 'Le Formateur dispense au Client la formation intitulée « {{intitule_formation}} », d’une durée de {{duree}}.'),
        Article('Déroulement', 'La formation a lieu du {{date_debut}} au {{date_fin}}, à l’adresse suivante : {{lieu_formation}}, pour {{nombre_participants}} participant(s).'),
        Article('Prix', 'Le prix de la formation est de {{montant}}. Il couvre l’animation, les supports pédagogiques et l’attestation de fin de formation.'),
        Article('Annulation', 'Toute annulation par le Client moins de {{delai_annulation}} avant le début de la formation donne lieu à la facturation de {{penalite_annulation}} du prix.'),
      ],
      clauses: ['confidentialite', 'propriete', ...kCommonClauses, 'exemplaires']),
  TemplateDef('prestation-graphisme', 'prestation', 'Contrat de création graphique',
      'Création d’identité visuelle, logo ou supports de communication.',
      roles: ['le Créateur', 'le Client'],
      articles: [
        Article('Objet', 'Le Créateur réalise pour le Client : {{objet}}.'),
        Article('Propositions et corrections', 'Le Créateur remet {{nombre_propositions}} proposition(s) et prend en compte {{nombre_corrections}} série(s) de corrections incluses dans le prix.'),
        Article('Prix', 'Le prix est de {{montant}}, dont un acompte de {{acompte}} versé à la signature.'),
        Article('Cession des droits', 'Après paiement intégral, le Créateur cède au Client les droits d’exploitation des créations retenues pour {{etendue_cession}}. Le Créateur peut citer la réalisation dans son portfolio, sauf opposition écrite du Client.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('prestation-evenement', 'prestation', 'Contrat de prestation événementielle',
      'Organisation ou animation d’un événement.',
      roles: ['le Prestataire', 'le Client'],
      articles: [
        Article('Objet', 'Le Prestataire assure la prestation suivante lors de l’événement « {{evenement}} » : {{objet}}.'),
        Article('Date et lieu', 'L’événement a lieu le {{date_evenement}} à {{lieu_evenement}}. Le Prestataire est présent à partir de {{heure_arrivee}}.'),
        Article('Prix', 'Le prix est de {{montant}}, dont un acompte de {{acompte}} à la réservation. Le solde est payé {{modalites_paiement}}.'),
        Article('Annulation', 'En cas d’annulation par le Client, l’acompte reste acquis au Prestataire. En cas d’annulation par le Prestataire, l’acompte est intégralement remboursé.'),
      ],
      clauses: ['force_majeure', ...kCommonClauses, 'exemplaires']),
  TemplateDef('co-traitance', 'partenariat', 'Convention de co-traitance',
      'Deux prestataires répondent ensemble à une même commande.',
      roles: ['le Mandataire', 'le Co-traitant'],
      articles: [
        Article('Objet', 'Les parties s’associent pour exécuter ensemble le marché suivant : {{objet}}, passé avec {{client_final}}.'),
        Article('Répartition des tâches', 'Le Mandataire réalise : {{taches_1}}. Le Co-traitant réalise : {{taches_2}}.'),
        Article('Répartition du prix', 'Le prix total de {{montant}} est réparti ainsi : {{repartition}}.'),
        Article('Responsabilité', 'Chaque partie répond de la bonne exécution de ses propres tâches. Le Mandataire est l’interlocuteur unique du client final.'),
      ],
      clauses: ['confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('apport-affaires', 'partenariat', 'Contrat d’apporteur d’affaires',
      'Commission versée pour la mise en relation avec des clients.',
      roles: ['l’Entreprise', 'l’Apporteur'],
      articles: [
        Article('Objet', 'L’Apporteur présente à l’Entreprise des clients potentiels pour les produits ou services suivants : {{objet}}.'),
        Article('Commission', 'L’Entreprise verse à l’Apporteur une commission de {{taux_commission}} % du chiffre d’affaires encaissé auprès de chaque client apporté, payable {{modalites_paiement}}.'),
        Article('Indépendance', 'L’Apporteur agit en toute indépendance. Il n’est ni salarié, ni mandataire de l’Entreprise et n’a pas le pouvoir de l’engager.'),
        Article('Suivi', 'L’Entreprise informe l’Apporteur des suites données à chaque mise en relation.'),
      ],
      clauses: ['duree', 'confidentialite', 'resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('cahier-des-charges', 'perso', 'Cahier des charges simple',
      'Présentation d’un besoin : contexte, objectifs, contraintes, livrables.',
      kind: TemplateKind.document,
      subject: 'Cahier des charges',
      paragraphs: [
        '@h2:Contexte',
        '{{contexte}}',
        '@h2:Objectifs',
        '{{objectifs}}',
        '@h2:Contraintes',
        '{{contraintes}}',
        '@h2:Livrables attendus',
        '{{livrables}}',
        '@h2:Calendrier',
        '{{calendrier}}',
      ]),
  // ---------------------------------------------------------------- lot 3 : prêt, travail, donation
  TemplateDef('pret-etudes', 'pret', 'Prêt pour financer des études',
      'Prêt à un étudiant avec différé de remboursement jusqu’à l’entrée dans la vie active.',
      roles: ['le Prêteur', 'l’Étudiant'],
      articles: [
        Article('Objet', 'Le Prêteur consent à l’Étudiant un prêt de {{montant}} ({{montant_en_lettres}}) destiné exclusivement à financer ses études : {{formation}}.'),
        Article('Versement', 'Les fonds sont versés {{modalites_versement}}, directement ou sur justificatif des frais de scolarité.'),
        Article('Différé', 'Le remboursement est différé jusqu’au {{date_debut}}, date prévue de fin d’études ou d’entrée dans la vie active.'),
        Article('Remboursement', 'À l’issue du différé, l’Étudiant rembourse le prêt en {{nombre_echeances}} échéances de {{montant_echeance}}. Le prêt est consenti {{interets}}.'),
        Article('Information', 'L’Étudiant informe le Prêteur de tout abandon ou changement de ses études et de toute modification de sa situation.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-immobilier', 'pret', 'Prêt entre particuliers pour un achat immobilier',
      'Prêt destiné à acquérir ou à construire un bien, avec garantie possible.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur consent à l’Emprunteur un prêt de {{montant}} ({{montant_en_lettres}}) destiné à financer l’opération immobilière suivante : {{objet}}, située à {{adresse_bien}}.'),
        Article('Conditions financières', 'Le prêt porte intérêt au taux annuel de {{taux_interet}} %. Il est remboursable en {{nombre_echeances}} échéances mensuelles de {{montant_echeance}}, la première étant due le {{date_debut}}.'),
        Article('Garantie', 'Pour garantir le remboursement, l’Emprunteur consent la garantie suivante : {{garantie}}. Les formalités nécessaires à cette garantie sont à la charge de l’Emprunteur.'),
        Article('Remboursement anticipé', 'L’Emprunteur peut rembourser tout ou partie du prêt avant son terme, sans pénalité, en prévenant le Prêteur {{preavis}} à l’avance.'),
        Article('Déchéance du terme', 'En cas de non-paiement d’une échéance resté sans effet après mise en demeure, le Prêteur peut exiger le remboursement immédiat du capital restant dû.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-compte-associe', 'pret', 'Convention de compte courant d’associé',
      'Avance de fonds d’un associé à sa société.',
      roles: ['l’Associé', 'la Société'],
      articles: [
        Article('Objet', 'L’Associé met à la disposition de la Société la somme de {{montant}} ({{montant_en_lettres}}), inscrite à son compte courant d’associé.'),
        Article('Rémunération', 'Les sommes avancées {{interets}}.'),
        Article('Retrait', 'L’Associé peut demander le remboursement de tout ou partie de son compte courant moyennant un préavis de {{preavis}}, sous réserve de la trésorerie de la Société.'),
        Article('Comptabilité', 'Les mouvements du compte courant sont enregistrés dans la comptabilité de la Société, qui remet à l’Associé un relevé sur demande.'),
      ],
      clauses: ['duree', ...kCommonClauses, 'exemplaires']),
  TemplateDef('pret-vehicule', 'pret', 'Prêt pour l’achat d’un véhicule',
      'Prêt à un particulier pour acquérir un véhicule, remboursable par mensualités.',
      roles: ['le Prêteur', 'l’Emprunteur'],
      articles: [
        Article('Objet', 'Le Prêteur consent à l’Emprunteur un prêt de {{montant}} ({{montant_en_lettres}}) pour l’acquisition du véhicule suivant : {{marque_modele}}, immatriculé {{immatriculation}}.'),
        Article('Remboursement', 'L’Emprunteur rembourse le prêt en {{nombre_echeances}} mensualités de {{montant_echeance}}, à partir du {{date_debut}}.'),
        Article('Intérêts', 'Le prêt est consenti {{interets}}.'),
        Article('Garantie', 'Jusqu’au remboursement complet, l’Emprunteur ne vend pas le véhicule sans l’accord écrit du Prêteur. Il le conserve assuré et en bon état.'),
      ],
      clauses: ['resiliation', ...kCommonClauses, 'exemplaires']),
  TemplateDef('promesse-embauche', 'travail', 'Promesse d’embauche',
      'Engagement de l’employeur d’embaucher un candidat à des conditions précises.',
      roles: ['l’Employeur', 'le Candidat'],
      articles: [
        Article('Engagement', 'L’Employeur s’engage à embaucher le Candidat en qualité de {{poste}}, à compter du {{date_debut}}, sous réserve de la signature du contrat de travail.'),
        Article('Conditions', 'La rémunération mensuelle brute est de {{montant}}. Le lieu de travail est {{lieu_travail}}. La durée du travail est de {{horaires}}.'),
        Article('Délai de réponse', 'Le Candidat dispose jusqu’au {{date_echeance}} pour accepter cette promesse en la signant. Passé ce délai, elle devient caduque.'),
        Article('Conditions suspensives', 'L’embauche est subordonnée à : {{conditions}}.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('travail-temps-partiel', 'travail', 'Contrat de travail à temps partiel',
      'Emploi à durée réduite avec horaires précis.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Engagement', 'Le Salarié est engagé en qualité de {{poste}} à temps partiel, à compter du {{date_debut}}, pour une durée {{duree}}.'),
        Article('Durée et horaires', 'La durée du travail est de {{horaires}}. Toute modification de la répartition des horaires est notifiée au Salarié dans un délai raisonnable.'),
        Article('Heures complémentaires', 'Des heures complémentaires peuvent être demandées dans la limite prévue par la réglementation applicable ; elles sont rémunérées en conséquence.'),
        Article('Rémunération', 'La rémunération mensuelle brute est de {{montant}}, calculée au prorata de la durée du travail.'),
        Article('Rupture', 'La rupture du contrat obéit aux règles de préavis et de forme prévues par la réglementation applicable.'),
      ],
      clauses: ['confidentialite', 'litiges', 'exemplaires']),
  TemplateDef('employe-maison', 'travail', 'Contrat d’employé de maison',
      'Emploi d’une personne pour des tâches domestiques ou familiales.',
      roles: ['l’Employeur', 'l’Employé'],
      articles: [
        Article('Engagement', 'L’Employé est engagé en qualité de {{poste}} au domicile de l’Employeur situé à {{lieu_travail}}, à compter du {{date_debut}}.'),
        Article('Tâches', 'L’Employé effectue les tâches suivantes : {{missions}}.'),
        Article('Horaires', 'Les horaires de travail sont les suivants : {{horaires}}. Le repos hebdomadaire est fixé le {{jour_repos}}.'),
        Article('Rémunération', 'L’Employé perçoit {{montant}} par mois, payables le {{jour_paiement}} de chaque mois.'),
        Article('Congés', 'L’Employé bénéficie de congés dans les conditions prévues par la réglementation applicable.'),
        Article('Rupture', 'Chaque partie peut mettre fin au contrat en respectant un préavis de {{preavis}}.'),
      ],
      clauses: ['confidentialite', 'litiges', 'exemplaires']),
  TemplateDef('travailleur-journalier', 'travail', 'Contrat de travailleur journalier',
      'Engagement pour un travail occasionnel payé à la journée.',
      roles: ['l’Employeur', 'le Travailleur'],
      articles: [
        Article('Objet', 'Le Travailleur est engagé pour accomplir le travail suivant : {{missions}}, du {{date_debut}} au {{date_fin}}.'),
        Article('Rémunération', 'Le Travailleur perçoit {{taux_journalier}} par journée travaillée, payés {{modalites_paiement}}.'),
        Article('Sécurité', 'L’Employeur fournit les équipements de sécurité nécessaires. Le Travailleur les utilise conformément aux consignes.'),
        Article('Fin de mission', 'Le contrat prend fin à la date prévue. Chaque partie peut y mettre fin plus tôt en prévenant l’autre {{preavis}} à l’avance.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('rupture-amiable-travail', 'travail', 'Accord de rupture amiable du contrat de travail',
      'Fin d’un contrat de travail d’un commun accord, avec indemnité.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Objet', 'Les parties conviennent de mettre fin d’un commun accord au contrat de travail conclu le {{date_contrat}}, dans lequel le Salarié occupe le poste de {{poste}}.'),
        Article('Date de fin', 'Le contrat prend fin le {{date_fin}}. Le Salarié exécute son travail jusqu’à cette date, sauf dispense convenue.'),
        Article('Indemnité', 'L’Employeur verse au Salarié une indemnité de rupture de {{montant}}, payable {{modalites_paiement}}, en plus des sommes dues au titre du contrat.'),
        Article('Documents', 'L’Employeur remet au Salarié, à la fin du contrat, son certificat de travail et le solde de tout compte.'),
        Article('Liberté du consentement', 'Chaque partie déclare avoir donné son accord librement, après avoir pu réfléchir et se faire conseiller.'),
      ],
      clauses: ['confidentialite', 'litiges', 'exemplaires']),
  TemplateDef('avenant-teletravail', 'travail', 'Avenant de télétravail',
      'Organisation du travail à distance : jours, matériel, frais.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Objet', 'Le présent avenant au contrat de travail du {{date_contrat}} organise le télétravail du Salarié à compter du {{date_debut}}.'),
        Article('Organisation', 'Le Salarié télétravaille {{jours_teletravail}}, depuis {{lieu_travail}}. Il reste joignable pendant les horaires convenus : {{horaires}}.'),
        Article('Matériel et frais', 'L’Employeur fournit : {{materiel}}. Les frais liés au télétravail sont pris en charge ainsi : {{prise_en_charge}}.'),
        Article('Confidentialité et sécurité', 'Le Salarié protège les données de l’entreprise, utilise uniquement les outils fournis et verrouille son poste en cas d’absence.'),
        Article('Réversibilité', 'Chaque partie peut mettre fin au télétravail en prévenant l’autre {{preavis}} à l’avance.'),
      ],
      clauses: ['confidentialite', 'exemplaires']),
  TemplateDef('engagement-confidentialite-salarie', 'travail', 'Engagement de confidentialité d’un salarié',
      'Protection des informations sensibles de l’entreprise.',
      roles: ['l’Employeur', 'le Salarié'],
      articles: [
        Article('Informations protégées', 'Sont confidentielles toutes les informations non publiques de l’Employeur auxquelles le Salarié a accès : {{informations}}.'),
        Article('Obligations', 'Le Salarié s’interdit de les divulguer, de les copier pour un usage personnel ou de les utiliser hors de ses fonctions, pendant le contrat et {{duree}} après sa fin.'),
        Article('Restitution', 'À la fin du contrat, le Salarié restitue tous les documents et supports contenant des informations confidentielles.'),
        Article('Sanctions', 'Tout manquement peut entraîner des sanctions disciplinaires et des poursuites en réparation du préjudice subi.'),
      ],
      clauses: ['litiges', 'exemplaires']),
  TemplateDef('donation-somme', 'donation', 'Donation d’une somme d’argent',
      'Don définitif d’une somme, avec acceptation du bénéficiaire.',
      roles: ['le Donateur', 'le Bénéficiaire'],
      articles: [
        Article('Donation', 'Le Donateur donne au Bénéficiaire, qui l’accepte, la somme de {{montant}} ({{montant_en_lettres}}), à titre gratuit et de manière irrévocable.'),
        Article('Remise des fonds', 'La somme est remise le {{date_versement}} par {{mode_versement}}. Le Bénéficiaire en donne quittance par la signature des présentes.'),
        Article('Intention libérale', 'Le Donateur déclare agir librement, par esprit de libéralité, et être en pleine capacité de disposer de cette somme.'),
        Article('Rapport et réserve', 'Les parties reconnaissent que cette donation peut être prise en compte dans la succession du Donateur selon la loi applicable.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('donation-bien-meuble', 'donation', 'Donation d’un bien mobilier',
      'Don d’un objet de valeur, d’un équipement ou d’un animal.',
      roles: ['le Donateur', 'le Bénéficiaire'],
      articles: [
        Article('Donation', 'Le Donateur donne au Bénéficiaire, qui l’accepte, le bien suivant : {{objet}}, d’une valeur estimée à {{montant}}.'),
        Article('État du bien', 'Le bien est donné dans l’état suivant : {{etat}}. Le Bénéficiaire reconnaît l’avoir examiné.'),
        Article('Remise', 'Le bien est remis au Bénéficiaire le {{date_versement}}. À compter de cette date, tous les risques et charges le concernant pèsent sur le Bénéficiaire.'),
        Article('Propriété', 'Le Donateur déclare être propriétaire du bien et libre de le donner, sans saisie ni droit d’un tiers.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('donation-vehicule', 'donation', 'Donation d’un véhicule',
      'Don d’un véhicule avec transfert des documents et de l’assurance.',
      roles: ['le Donateur', 'le Bénéficiaire'],
      articles: [
        Article('Donation', 'Le Donateur donne au Bénéficiaire, qui l’accepte, le véhicule suivant : {{marque_modele}}, immatriculé {{immatriculation}}, numéro de série {{numero_serie}}, kilométrage {{kilometrage}}.'),
        Article('Documents', 'Le Donateur remet au Bénéficiaire la carte grise, les clés et les documents du véhicule. Les formalités de changement de titulaire sont à la charge du Bénéficiaire.'),
        Article('Assurance', 'À compter de la remise, le Bénéficiaire fait assurer le véhicule à ses frais et supporte toutes les charges qui s’y rattachent.'),
        Article('État du véhicule', 'Le véhicule est donné dans l’état suivant : {{etat_vehicule}}, que le Bénéficiaire déclare connaître.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('donation-avec-charges', 'donation', 'Donation avec charges',
      'Don conditionné par une obligation que le bénéficiaire s’engage à respecter.',
      roles: ['le Donateur', 'le Bénéficiaire'],
      articles: [
        Article('Donation', 'Le Donateur donne au Bénéficiaire, qui l’accepte, {{objet}}.'),
        Article('Charges', 'Cette donation est faite à la charge, pour le Bénéficiaire, de : {{charges}}.'),
        Article('Inexécution', 'Si le Bénéficiaire n’exécute pas ces charges malgré une mise en demeure restée sans effet pendant {{delai}}, le Donateur peut demander la révocation de la donation devant le juge compétent.'),
        Article('Libéralité', 'Le Donateur déclare agir librement et en pleine capacité.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('donation-immobiliere', 'donation', 'Projet de donation d’un bien immobilier',
      'Projet d’acte de donation d’un terrain ou d’une maison.',
      roles: ['le Donateur', 'le Bénéficiaire'],
      articles: [
        Article('Donation', 'Le Donateur donne au Bénéficiaire, qui l’accepte, le bien immobilier suivant : {{objet}}, situé à {{adresse_bien}}, d’une valeur estimée à {{montant}}.'),
        Article('Origine de propriété', 'Le Donateur déclare être propriétaire du bien en vertu de : {{origine_propriete}}, et que ce bien est libre de toute hypothèque ou saisie, sauf : {{charges_existantes}}.'),
        Article('Entrée en jouissance', 'Le Bénéficiaire devient propriétaire et entre en jouissance du bien le {{date_versement}}.'),
        Article('Formalités', 'Une donation immobilière doit en principe être constatée par acte authentique devant notaire et enregistrée. Ce document est un projet à faire vérifier et authentifier avant toute portée juridique.'),
        Article('Frais', 'Les frais, droits et taxes de la donation sont supportés par {{frais}}.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  TemplateDef('don-association', 'donation', 'Convention de don à une association',
      'Don ou mécénat à une association, avec reçu.',
      roles: ['le Donateur', 'l’Association'],
      articles: [
        Article('Objet', 'Le Donateur verse à l’Association un don de {{montant}} ({{montant_en_lettres}}) pour soutenir son action : {{objet}}.'),
        Article('Versement', 'Le don est versé le {{date_versement}} par {{mode_versement}}.'),
        Article('Utilisation', 'L’Association utilise le don conformément à son objet et à l’affectation indiquée ci-dessus, et en rend compte au Donateur sur demande.'),
        Article('Reçu', 'L’Association remet au Donateur un reçu du don, pour les démarches qu’il peut avoir à effectuer.'),
      ],
      clauses: [...kCommonClauses, 'exemplaires']),
  // ---------------------------------------------------------------- personnalisés
  TemplateDef('note-interne', 'perso', 'Note interne', 'Communication interne à une équipe.', kind: TemplateKind.document,
      paragraphs: [
        '@h:Note interne',
        'De : {{signataire}} — À : {{destinataires}} — Date : {{date}}',
        'Objet : {{objet}}',
        '{{contenu}}',
      ]),
  TemplateDef('compte-rendu', 'perso', 'Compte rendu', 'Résumé d’une réunion ou d’une visite.', kind: TemplateKind.document,
      paragraphs: [
        '@h:Compte rendu',
        'Date : {{date}} — Lieu : {{lieu}} — Participants : {{participants}}',
        '@h2:Points abordés',
        '{{points}}',
        '@h2:Décisions et actions',
        '{{decisions}}',
      ]),
  TemplateDef('page-vierge-titre', 'perso', 'Document avec titre', 'Page vierge avec titre, référence et date.',
      kind: TemplateKind.document,
      paragraphs: [
        '@h:{{objet}}',
        'Référence : {{reference}} — {{lieu}}, le {{date}}',
        ' ',
      ]),
];

TemplateDef? templateById(String id) {
  for (final t in kTemplates) {
    if (t.id == id) return t;
  }
  return null;
}

const _kMuted = 0xFF666666;

Paragraph _p(String text,
    {ParaPreset preset = ParaPreset.normal,
    ParaAlign align = ParaAlign.left,
    bool bold = false,
    bool italic = false,
    double? size,
    int? color,
    double after = 6,
    double before = 0}) {
  final base = CharStyle(bold: bold, italic: italic, size: size ?? 11, color: color ?? 0xFF000000);
  final p = Paragraph(runs: [TextRun(text, base)], align: align, spaceAfter: after, spaceBefore: before);
  if (preset != ParaPreset.normal) {
    p.applyPreset(preset);
    p.runs = [TextRun(text, p.runs.first.style.copyWith(italic: italic, color: color))];
  }
  p.align = align;
  p.spaceAfter = after;
  if (before > 0) p.spaceBefore = before;
  return p;
}

/// Texte sur plusieurs lignes → un paragraphe par ligne (le texte d'un paragraphe ne contient jamais de saut de ligne).
void _multi(List<Block> out, String s, {ParaAlign align = ParaAlign.left, double after = 6, bool bold = false}) {
  final lines = s.split('\n');
  for (var i = 0; i < lines.length; i++) {
    out.add(_p(lines[i], align: align, bold: bold, after: i == lines.length - 1 ? after : 0));
  }
}

List<TextRun> _cell(String s, {bool bold = false, bool italic = false, double size = 10.5, int? color}) =>
    [TextRun(s, CharStyle(bold: bold, italic: italic, size: size, color: color ?? 0xFF000000))];

String _roleLabel(String r) => r.replaceFirst(RegExp(r"^(le |la |l’|l')"), '').toUpperCase();

/// Séparateur décoratif centré.
Paragraph _ornament(int color) =>
    _p('• • •', align: ParaAlign.center, color: color, size: 10, after: 14);

/// Construit le document d'un modèle avec son design : titre, tableau des parties,
/// préambule, articles numérotés, lieu et date, signatures et emplacement du cachet.
DocModel buildTemplate(TemplateDef t,
    {DateTime? now, String? designId, String? paletteId, bool withHeader = false}) {
  final design = designId ?? defaultDesignFor(t.category);
  final pal = paletteById(paletteId ?? 'marine');
  final c1 = pal.primary, c2 = pal.accent;
  final blocks = <Block>[];
  switch (t.kind) {
    case TemplateKind.contract:
      blocks.add(_p(t.title.toUpperCase(), preset: ParaPreset.title, align: ParaAlign.center, after: 4));
      blocks.add(_p('Contrat n° {{numero_contrat}}', align: ParaAlign.center, italic: true, color: _kMuted, size: 10.5, after: 6));
      blocks.add(_ornament(c2));
      blocks.add(_p(kDraftNote, italic: true, size: 8.5, color: 0xFFB3261E, align: ParaAlign.center, after: 8));
      blocks.add(_p('ENTRE LES SOUSSIGNÉS', bold: true, size: 10.5, color: c2, after: 6));
      final n = t.roles.length;
      blocks.add(TableBlock(borders: true, cells: [
        [for (final r in t.roles) _cell(_roleLabel(r), bold: true, size: 9.5, color: c2)],
        [for (var i = 1; i <= n; i++) _cell('{{partie_$i}}', bold: true, size: 11)],
        [for (var i = 1; i <= n; i++) _cell('Adresse : {{adresse_partie_$i}}')],
        [for (var i = 1; i <= n; i++) _cell('Identification : {{id_partie_$i}}')],
        [for (var i = 1; i <= n; i++) _cell('Contact : {{contact_partie_$i}}')],
      ]));
      blocks.add(_p('Les soussignés sont ci-après désignés ensemble « les Parties ».',
          align: ParaAlign.justify, italic: true, size: 10, color: _kMuted, before: 6, after: 10));
      blocks.add(_p('PRÉAMBULE', bold: true, size: 10.5, color: c2, after: 4));
      blocks.add(_p(
          'Les Parties se sont rapprochées afin de définir, dans un esprit de loyauté et de bonne foi, les conditions de leur accord. Elles ont arrêté ce qui suit.',
          align: ParaAlign.justify, after: 12));
      var k = 1;
      void article(Article a) {
        blocks.add(_p('ARTICLE $k — ${a.title.toUpperCase()}', preset: ParaPreset.heading2));
        blocks.add(_p(a.text, align: ParaAlign.justify));
        k++;
      }

      for (final a in t.articles) {
        article(a);
      }
      for (final c in t.clauses) {
        final a = kClauses[c];
        if (a != null) article(a);
      }
      blocks.add(_p('Fait à {{lieu}}, le {{date}}, en deux exemplaires originaux, un pour chaque Partie.',
          before: 10, after: 12, bold: true));
      List<List<TextRun>> row(List<TextRun> Function(int roleIndex) f, {List<TextRun>? middle}) {
        if (n == 2) return [f(0), middle ?? _cell(' '), f(1)];
        return [for (var i = 0; i < n; i++) f(i)];
      }

      blocks.add(TableBlock(borders: false, cells: [
        row((i) => _cell(_roleLabel(t.roles[i]), bold: true, size: 10, color: c1),
            middle: _cell('CACHET', bold: true, size: 9, color: c2)),
        row((i) => _cell('Lu et approuvé, bon pour accord', italic: true, size: 9, color: _kMuted),
            middle: _cell('(emplacement)', italic: true, size: 9, color: _kMuted)),
        for (var s = 0; s < 4; s++) row((i) => _cell(' ')),
        row((i) => _cell('{{partie_${i + 1}}}', bold: true, size: 10.5)),
        row((i) => _cell('Signature', italic: true, size: 9, color: _kMuted)),
      ]));
    case TemplateKind.letter:
      if (!withHeader) {
        _multi(blocks, '{{entreprise}}\n{{adresse}}\n{{telephone}} — {{email}}', after: 14);
      }
      blocks.add(_p('{{lieu}}, le {{date}}', align: ParaAlign.right, after: 14));
      _multi(blocks, '{{nom_client}}\n{{adresse_partie_2}}', after: 14);
      blocks.add(_p('Réf. : {{reference}}', size: 10, color: _kMuted, after: 2));
      blocks.add(_p('Objet : ${t.subject}', bold: true, preset: ParaPreset.heading3, after: 12));
      blocks.add(_p('Madame, Monsieur,', after: 8));
      for (final s in t.paragraphs) {
        blocks.add(_p(s, align: ParaAlign.justify));
      }
      blocks.add(_p('Veuillez agréer, Madame, Monsieur, l’expression de mes salutations distinguées.',
          align: ParaAlign.justify, before: 6, after: 8));
      blocks.add(TableBlock(borders: false, cells: [
        [_cell(' '), _cell('{{signataire}}', bold: true, size: 11)],
        [_cell(' '), _cell('{{fonction_signataire}}', italic: true, size: 10, color: _kMuted)],
        for (var s = 0; s < 4; s++) [_cell(' '), _cell(' ')],
      ]));
    case TemplateKind.document:
      TableBlock? table;
      for (final s in t.paragraphs) {
        if (s.startsWith('@h2:')) {
          table = null;
          blocks.add(_p(s.substring(4).toUpperCase(), preset: ParaPreset.heading2));
        } else if (s.startsWith('@h:')) {
          table = null;
          blocks.add(_p(s.substring(3), preset: ParaPreset.title, align: ParaAlign.center, after: 6));
          blocks.add(_ornament(c2));
        } else if (s.startsWith('@t:')) {
          final cols = s.substring(3).split('|');
          table = TableBlock(borders: true, cells: [
            [for (final c in cols) _cell(c, bold: true, color: c1)]
          ]);
          blocks.add(table);
        } else if (s.startsWith('@r:')) {
          final cols = s.substring(3).split('|');
          table?.cells.add([for (final c in cols) _cell(c.trim())]);
        } else if (s.startsWith('@s:')) {
          table = null;
          blocks.add(Paragraph(spaceAfter: 24));
          blocks.add(TableBlock(borders: false, cells: [
            [_cell(' '), _cell(s.substring(3), bold: true, size: 11)],
            for (var i = 0; i < 4; i++) [_cell(' '), _cell(' ')],
          ]));
        } else {
          table = null;
          blocks.add(_p(s, align: ParaAlign.justify));
        }
      }
  }
  final model = DocModel(blocks: blocks, fields: {'date': _dateFr(now ?? DateTime.now())});
  applyDesign(model, design, pal.id);
  return model;
}

String _dateFr(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Catégorie de document (liste « Mes contrats » / « Mes documents ») pour un modèle.
String documentCategoryFor(TemplateDef t) => switch (t.category) {
      'courrier' => 'courrier',
      'administratif' => 'administratif',
      'perso' => 'document',
      _ => t.kind == TemplateKind.contract ? 'contrat' : 'document',
    };
