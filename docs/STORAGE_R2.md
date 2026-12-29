# Photos et vidéos : fonctionnement et branchement de Cloudflare R2

## Chemin d'un fichier

1. L'appareil réduit la photo (2560 px au plus, JPEG, sans les informations de l'appareil
   photo : lieu, date, modèle). Une vidéo part telle quelle.
2. Il la chiffre par blocs de 1 Mio (AES-256-GCM, construction STREAM) avec une clé
   utilisée une seule fois.
3. `POST /v1/media` donne un lien d'envoi signé (10 minutes, taille fixée).
4. `POST /v1/media/{id}/complete` indique les conversations autorisées à le lire.
5. La clé, la taille et l'aperçu voyagent dans le message chiffré (MLS). Le serveur et
   le stockage n'ont que des octets illisibles.
6. `GET /v1/media/{id}` donne un lien de lecture aux seuls membres de ces conversations.

Durées : 24 heures pour un statut. Un fichier de discussion est effacé dès que tous les
appareils destinataires ont dit l'avoir (`POST /v1/media/:id/received`), après 14 jours au
plus. Un fichier de canal ou de groupe public reste 45 jours après sa publication. L'appareil
garde sa copie chiffrée. L'application récupère seule les fichiers jusqu'à 16 Mo ; les plus
gros à l'ouverture. Vidéos : envoyées en 720p au plus. Limite : 100 Mo (`MEDIA_MAX_BYTES`).

## Stockages

| `MEDIA_STORE` | Usage |
|---|---|
| `off` | Par défaut : l'application dit que les photos ne sont pas activées |
| `local` | Dossier du serveur, développement et tests seulement |
| `r2` | Cloudflare R2 |

## Brancher R2 (rien à changer dans le code)

1. Cloudflare → R2 : activer R2 (un moyen de paiement est demandé).
2. Créer le bucket privé `gudvib-media`.
3. « Manage R2 API Tokens » : un jeton « Object Read & Write » limité à ce bucket.
4. Dans les réglages secrets du serveur de l'API (jamais dans le dépôt ni dans une
   conversation), trois valeurs : `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`,
   `R2_SECRET_ACCESS_KEY`. Le stockage s'allume seul quand elles sont bien formées ;
   `GET /v1/health/media` répond `ok` ou nomme la valeur fautive.
5. Règle CORS du bucket, avec les origines du site web :

```json
[{"AllowedOrigins": ["https://gudvib-app.vercel.app"],
  "AllowedMethods": ["GET", "PUT"],
  "AllowedHeaders": ["content-type", "range"]}]
```

6. Règle de cycle de vie : supprimer les objets après 31 jours (filet de sécurité, par
   exemple pour les fichiers d'un compte supprimé).

La signature des liens R2 est testée, mais jamais contre un vrai bucket : à vérifier au
branchement (envoi, lecture, effacement).

## Fichiers, galerie, compression et lecture progressive

- **Fichiers** : tout type, envoyés octet pour octet (100 Mo au plus), nom nettoyé à la
  réception. Une photo envoyée ainsi garde ses informations (lieu, date) : l'application
  le dit avant l'envoi.
- **Galerie intégrée** (Android) : photos et vidéos choisies sans quitter l'application.
  Google Play demande de justifier l'accès à toute la galerie au moment de publier.
- **Vidéos** (Android) : réencodées en 1080p sans les informations de l'appareil ; si
  c'est impossible, l'original part.
- **Lecture pendant le téléchargement** (Android) : les blocs sont chiffrés un par un.
  L'application les sert au lecteur par une adresse locale secrète (127.0.0.1), et va
  chercher n'importe quelle partie (`Range`). Un bloc modifié n'est jamais lu.

## Pas encore fait

- Galerie, compression et lecture progressive : **jamais essayées sur un téléphone**.
- Un navigateur télécharge la vidéo entière avant de la lire et ne la compresse pas.
- Choix d'une seule photo à la fois dans la galerie.
- Un fichier est chargé en entier en mémoire : à surveiller sur les vieux téléphones.
