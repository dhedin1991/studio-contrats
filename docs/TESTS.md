# Tests et critères de validation

Tests automatiques : plus de 140 tests lancés à chaque envoi par GitHub Actions (onglet Actions). Le build n'est publié que s'ils passent.

| # | Critère du cahier des charges | Vérification automatique | À valider sur appareil |
|---|---|---|---|
| 1 | Document vierge | templates_test, database_test | oui |
| 2 | Contrat multipage | layout_test, design_test, export_test | oui |
| 3 | Image en arrière-plan | elements_test | oui |
| 4 | Superposition texte/images | elements_test (calques), export_test | oui |
| 5 | Cachet circulaire personnalisé | stamp_test, design_test | oui |
| 6 | Modification d'un cachet enregistré | edit_in_doc_test | oui |
| 7 | Création/insertion d'une signature | signature_test, edit_in_doc_test | oui |
| 8 | Position d'une signature | elements_test, export_ui_test (contrôle qualité) | oui |
| 9 | En-têtes sur plusieurs pages | elements_test | oui |
| 10 | Qualité PDF | export_test (PDF + aperçus) | oui : ouvrir le PDF |
| 11 | Qualité DOCX | export_ui_test (XML valide), export_test | oui : ouvrir dans Word |
| 12 | Même document Android/Windows | sync_test (format commun) | oui : 2 appareils |
| 13 | Synchronisation après modification | sync_test (2 bases, conflits) | oui |
| 14 | Hors connexion | aucun code réseau dans l'application | oui : mode avion |
| 15 | Récupération après fermeture | enregistrement 0,8 s + à la mise en pause, versions | oui : fermer de force |

Captures d'écran réelles : `test/screenshots_test.dart` (affichées dans les journaux de test).
Schéma de base : `docs/base_de_donnees.sql` (vérifié identique à la base réelle par un test).

**Limite connue** : les tests automatiques ne remplacent pas un essai sur un vrai téléphone et un vrai PC (Word réel, imprimante, SAF Android, empreinte digitale). Voir la colonne de droite.
