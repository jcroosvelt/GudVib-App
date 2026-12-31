# Runbook — APK

Les APK sont **compilés hors de GitHub** (session de développement) puis **signés par
GitHub Actions** (`sign-apk.yml`).

## Une seule fois : la clé de signature (propriétaire)
Sur votre ordinateur, jamais dans le dépôt :

```bash
keytool -genkeypair -v -keystore gudvib-release.jks -alias gudvib \
  -keyalg RSA -keysize 4096 -validity 10000
base64 -w0 gudvib-release.jks      # macOS : base64 -i gudvib-release.jks
```

Sur GitHub : *Settings → Environments → `release-signing`*, ajouter les secrets
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`. **Sauvegardez la clé et les mots de passe** : sans eux, plus aucune
mise à jour de l'application n'est possible.

## À chaque version
1. `infra/build-env/build-apk.sh` (serveur et identifiant Google publics déjà indiqués)
2. Committer `apk/unsigned/*.apk` et pousser.
3. Télécharger l'artefact `gudvib-signed-apk` du workflow « Sign APK ».

Les APK ajoutés à Git restent dans son historique (quelques dizaines de Mo chacun) : ne
pousser que les versions à signer.

## Version bêta à télécharger
Lien fixe : https://gudvib-app.vercel.app/telecharger

Chaque nouvelle version **remplace** le fichier `apk/beta/GudVib.apk`, au même lien.
Avant de compiler, augmenter le numéro après `+` dans `apps/mobile/pubspec.yaml`, et
signer avec la même clé : le téléphone met alors l'application à jour sans la désinstaller.
Les anciennes versions restent dans l'historique Git.

## Un seul fichier

`GudVib.apk` contient `arm64-v8a` et `armeabi-v7a` : tous les téléphones et tablettes
Android. Un Chromebook à processeur Intel ou AMD l'exécute par la traduction ARM de
ChromeOS (pas encore essayé avec GudVib).

La compilation produit un APK avec trois processeurs. Avant de signer : le compresser
(`zipalign -z -P 16 4`), retirer `lib/x86_64/` (`zip -qd`), réaligner sans recompresser
(`zipalign -f -P 16 4`) et signer.

Pour la mise à jour depuis l'application : Administration → Versions de l'application (voir
`docs/ADMIN.md`).

Sur ChromeOS, la fenêtre s'ouvre agrandie (manifeste). Un APK ne s'installe pas
directement sous Windows ou macOS.

## Installer sur un Chromebook

Débogage ADB activé, dans le Terminal Linux  :

```bash
wget -qO- https://github.com/jcroosvelt/GudVib-App/raw/main/apk/chromebook.sh | bash
```

## Si Maven Central répond 429
Copier `infra/build-env/maven-mirror.init.gradle` dans `~/.gradle/init.d/`.

## Nom du fichier téléchargé

Le lien reste `/GudVib.apk`, mais le fichier enregistré porte la version
(`GudVib1.1.6.apk`). À chaque nouvel APK posé dans `apk/beta/`, mettre ce nom à
jour dans les en-têtes de `vercel.json`.
