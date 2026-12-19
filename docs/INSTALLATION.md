# Installation de Studio Contrats

Téléchargez les fichiers depuis le dépôt GitHub : **Releases ▸ Dernier build** (dépôt privé : connectez-vous d'abord avec le compte dhedin1991).

## Windows
1. Téléchargez **StudioContrats-Setup.exe** et double-cliquez dessus.
2. Si Windows affiche « Windows a protégé votre ordinateur » (application non signée) : **Informations complémentaires ▸ Exécuter quand même**.
3. Suivez l'assistant (français). Un raccourci peut être créé sur le Bureau.
4. Variante sans installation : **StudioContrats-Windows.zip** → clic droit ▸ Extraire tout ▸ lancer `studio_contrats.exe`.

Désinstallation : Paramètres Windows ▸ Applications. Vos documents (base locale) ne sont pas supprimés.

## Android
1. Téléchargez **StudioContrats-Android.apk** sur le téléphone.
2. Ouvrez le fichier. Android demande d'autoriser l'installation depuis cette source : acceptez (Paramètres ▸ Sécurité ▸ Installer des applications inconnues).
3. Installez, puis ouvrez Studio Contrats.

Mise à jour : installez le nouvel APK par-dessus l'ancien (vos documents sont conservés).

## Où sont mes données ?
Dans une base locale sur l'appareil (SQLite). Rien n'est envoyé sur Internet. Voir `SAUVEGARDE.md`.

## Compiler soi-même
Le projet se compile automatiquement avec GitHub Actions (`.github/workflows/build.yml`) : à chaque envoi sur `main`, les tests, l'APK, le ZIP et le Setup.exe sont produits.
