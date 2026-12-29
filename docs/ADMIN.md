# Espace d'administration

Dans l'application : menu latéral, bouton **Administration** (visible seulement par
le compte du propriétaire). En français seulement.

## Qui est administrateur
L'adresse Google vérifiée du propriétaire, gardée dans le code sous forme d'empreinte
(le dépôt est public). La variable `ADMIN_EMAILS` du serveur (adresses séparées par
des virgules) la remplace. Le rôle est donné **à la connexion Google** : un compte déjà
connecté doit se déconnecter puis se reconnecter une fois. Il est retiré à la connexion
suivante si l'adresse sort de la liste. Le serveur le vérifie à chaque appel.

## Ce qu'on y fait
| Page | Actions |
|---|---|
| Tableau de bord | « Météo » du service, comptes, activité, contenus, stockage, inscriptions sur 14 jours |
| Comptes | Chercher, suspendre, réactiver, déconnecter les appareils, retirer la photo |
| Signalements | Classer, suspendre le compte ou le canal, retirer une publication |
| Demandes d'aide | Répondre (lu dans Aide, « Mes demandes »), marquer traitée |
| Canaux et groupes publics | Certifier, suspendre, rétablir |
| Annonces | Bannière chez tous les comptes (info, fête, alerte ; 1 à 30 jours) |
| Interrupteurs et versions | Fermer les inscriptions, suspendre la création de canaux et groupes publics, versions minimale et dernière |
| Journal | Chaque action, gardée un an |

L'administration ne lit aucune discussion, aucun groupe privé, fichier ni statut : ils
sont chiffrés sur les appareils. Les canaux et groupes publics ne le sont pas. Un administrateur ne peut pas en suspendre un autre.

## Mise en ligne
1. Migration `0020_admin.sql` sur la base (`pnpm migrate:up`) **avant** de fusionner dans
   `main` : sans elle, plus personne ne peut se connecter au nouveau serveur. Au
   29/12/2026, **elle n'est pas encore appliquée** à la base Neon.
2. Déployer le serveur (branche `main`).
3. Compiler et signer un nouvel APK ([runbook](runbooks/apk.md)).
4. Se déconnecter puis se reconnecter avec le compte du propriétaire.

## Limites
Jamais essayé sur un téléphone ni avec une vraie connexion Google. Les réponses et
annonces n'envoient pas de notification. L'application n'oblige pas encore à se mettre
à jour d'après la version minimale au-delà de ce qu'elle faisait déjà.
