# Administration

## Qui est administrateur

À chaque connexion avec Google, le serveur compare l'empreinte SHA-256 de l'adresse
vérifiée à `ADMIN_EMAIL_SHA256` (par défaut : celle du propriétaire). Si elle
correspond, le compte est inscrit dans `admin_accounts`, sinon il en est retiré.
Aucune adresse n'est écrite dans le code. Un compte déjà connecté doit se
**déconnecter puis se reconnecter une fois**.

Pour calculer une empreinte : `printf '%s' 'adresse@exemple.com' | sha256sum`.

## Ce que l'administration permet

| Écran | Actions |
|---|---|
| Tableau de bord | Comptes, actifs, groupes, canaux, envois en attente, taille de la base, inscriptions sur 14 jours, effacer ce qui a expiré |
| Comptes | Chercher, suspendre, réactiver, déconnecter partout (jamais un administrateur) |
| Signalements | Ignorer, suspendre le compte ou le canal, retirer la publication signalée |
| Canaux | Badge « vérifié », suspendre, rétablir |
| Demandes d'aide | Répondre (lu dans « Aide & Support → Mes demandes »), classer |
| Annonces | Publier un message à tous pour 1, 7 ou 30 jours, le retirer |
| Réglages | Fermer les inscriptions, bloquer les nouveaux canaux, suspendre les publications, versions acceptées |
| Journal | Les décisions prises, gardées un an |

## Limites

- Les discussions, groupes et statuts sont chiffrés de bout en bout : l'administration
  ne les lit pas.
- Les publications et commentaires des canaux sont publics et lisibles par le serveur.
- Chaque route `/v1/admin/*` répond 404 à tout autre compte ; le bouton de
  l'application ne donne aucun droit à lui seul.
- Une annonce fermée réapparaît au prochain démarrage de l'application.
- La version minimale n'est aujourd'hui signalée que dans « À propos » : elle ne
  bloque pas l'application.

## Mise en ligne

1. **D'abord** la migration : `DATABASE_URL=… pnpm migrate:up` (ajoute `0019_admin`).
   Sans elle, la nouvelle API refuse les connexions.
2. Publier l'API.
3. Compiler et signer un nouvel APK avec la même clé que la version installée.
