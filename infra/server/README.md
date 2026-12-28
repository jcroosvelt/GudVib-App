# Mettre le serveur en ligne (Oracle Cloud, Ubuntu)

Aucune valeur secrète ne s’écrit dans le dépôt ni dans une conversation.

## 1. La machine

Ubuntu 24.04, adresse IP publique, clé SSH téléchargée. Dans la « Security List »
de son réseau, ouvrir en entrée les ports TCP **80** et **443**.

## 2. Les réglages sur GitHub

Dépôt → **Settings → Secrets and variables → Actions → New repository secret** :

| Secret | Valeur |
|---|---|
| `DEPLOY_HOST` | adresse IP publique de la machine |
| `DEPLOY_SSH_KEY` | tout le contenu du fichier de la clé privée SSH |
| `DATABASE_URL` | Neon → projet `gudvib` → Connect (l’adresse commence par `postgresql://`) |
| `AUTH_TOKEN_SECRET` | 40 caractères au hasard (lettres et chiffres) |
| `PIN_PEPPER` | 40 autres caractères au hasard |

**Gardez une copie de `AUTH_TOKEN_SECRET` et `PIN_PEPPER`** dans un gestionnaire de
mots de passe : GitHub ne les réaffiche pas, et sans `PIN_PEPPER` les codes à
4 chiffres déjà choisis ne sont plus vérifiables.

Variables facultatives (onglet **Variables**) : `API_DOMAIN` (par exemple
`api.votredomaine`, après avoir créé un enregistrement DNS de type A vers la
machine), `GOOGLE_CLIENT_IDS`, `CORS_ORIGINS`.

Sans `API_DOMAIN`, l’adresse est `<IP avec des tirets>.sslip.io`. Cela suffit pour
essayer ; avant de distribuer l’application, utilisez votre propre domaine.

## 3. Lancer

Onglet **Actions → Deploy the API → Run workflow**. La dernière étape vérifie que
le serveur répond en HTTPS. Relancer plus tard met le serveur à jour.

## Ce qui n’est pas encore branché

Fichiers (R2), appels (LiveKit), notifications (Firebase) : réglages à ajouter à
`install.sh` quand les comptes existeront.
