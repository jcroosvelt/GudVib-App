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

Durées : 24 heures pour un statut, 30 jours pour une conversation. L'API efface alors le
fichier. L'appareil garde sa copie chiffrée. Limite : 100 Mo (`MEDIA_MAX_BYTES`).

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
4. Sur le serveur de l'API, dans les réglages secrets (jamais dans le dépôt ni dans une
   conversation) : `MEDIA_STORE=r2`, `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`,
   `R2_SECRET_ACCESS_KEY`, `R2_BUCKET=gudvib-media`.
5. Règle CORS du bucket, avec les origines du site web :

```json
[{"AllowedOrigins": ["https://gudvib-app.vercel.app"],
  "AllowedMethods": ["GET", "PUT"],
  "AllowedHeaders": ["content-type"]}]
```

6. Règle de cycle de vie : supprimer les objets après 31 jours (filet de sécurité, par
   exemple pour les fichiers d'un compte supprimé).

La signature des liens R2 est testée, mais jamais contre un vrai bucket : à vérifier au
branchement (envoi, lecture, effacement).

## Pas encore fait

- Compression des vidéos, lecture pendant le téléchargement.
- Galerie intégrée (le sélecteur de photos du système est utilisé).
- Envoi de documents et « envoyer en qualité d'origine ».
- Un fichier est chargé en entier en mémoire : à surveiller sur les vieux téléphones.
