# Sauvegarde, restauration et synchronisation

Tout fonctionne hors connexion. Page : **Sauvegarde et synchronisation** (Navigateur).

## Sauvegarder
- « Créer une sauvegarde » : un fichier `.studiobackup` (documents, versions, images, cachets, signatures, en-têtes, modèles). Votre mot de passe et votre empreinte n'y sont jamais inclus.
- Une sauvegarde automatique est faite chaque jour sur l'appareil (7 conservées, dossier `sauvegardes` à côté de la base).
- Copiez régulièrement le fichier `.studiobackup` hors de l'appareil (clé USB, Drive…).

## Restaurer
« Restaurer une sauvegarde » :
- **Fusionner** (recommandé) : ajoute ce qui manque et garde la version la plus récente de chaque document ; rien n'est perdu.
- **Tout remplacer** : remplace tout, après une copie de sécurité automatique de l'état actuel.

## Revenir à une ancienne version d'un document
Éditeur ▸ Outils ▸ Historique des versions ▸ Restaurer (l'état actuel est lui aussi conservé).

## Synchroniser Android et Windows
- **Par fichier** : « Envoyer vers l'autre appareil » → transférez le fichier → « Recevoir de l'autre appareil ». Refaites dans l'autre sens pour échanger les changements.
- **Par dossier partagé** (OneDrive, Google Drive, Dropbox, Syncthing) : « Choisir le dossier et synchroniser » sur chaque appareil. Sur Android, certains dossiers sont inaccessibles : utilisez le fichier.
- **Conflits** : le plus récent gagne ; si les deux appareils ont modifié le même document, l'autre version est gardée dans une copie « (conflit …) ». Aucune donnée n'est écrasée sans trace.
- Les suppressions définitives sont propagées.

## Cloud automatique
Non activé. Il ne le sera qu'avec votre accord, après présentation du fournisseur et de ses coûts. Voir `CLOUD.md`.
