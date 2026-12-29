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
Lien fixe : https://github.com/jcroosvelt/GudVib-App/raw/main/apk/beta/GudVib.apk

Chaque nouvelle version **remplace** les deux fichiers ci-dessous, aux mêmes liens.
Avant de compiler, augmenter le numéro après `+` dans `apps/mobile/pubspec.yaml`, et
signer avec la même clé : le téléphone met alors l'application à jour sans la désinstaller.
Les anciennes versions restent dans l'historique Git.

## Deux fichiers : Android, et Intel à part

| Fichier dans `apk/beta/` | Processeurs | Pour |
|---|---|---|
| `GudVib.apk` (lien principal) | `arm64-v8a`, `armeabi-v7a` | tous les téléphones et tablettes Android, Chromebook ARM |
| `GudVib-intel.apk` | `x86_64` | Chromebook et PC à processeur Intel ou AMD |

La compilation produit un APK avec les trois processeurs. Avant de signer : le compresser
(`zipalign -z -P 16 4`), puis en faire deux copies en retirant des dossiers
`lib/<processeur>/` (`zip -qd`), réaligner sans recompresser (`zipalign -f -P 16 4`) et
signer chacune.

Sur ChromeOS, la fenêtre s'ouvre agrandie (manifeste). Un APK ne s'installe pas
directement sous Windows ou macOS.

## Installer sur un Chromebook

Débogage ADB activé, dans le Terminal Linux (le script choisit le bon fichier) :

```bash
wget -qO- https://github.com/jcroosvelt/GudVib-App/raw/main/apk/chromebook.sh | bash
```

## Si Maven Central répond 429
Copier `infra/build-env/maven-mirror.init.gradle` dans `~/.gradle/init.d/`.
