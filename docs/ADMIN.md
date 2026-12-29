# Administration

Un bouton « Administration » apparaît dans le menu du seul compte administrateur. Pour les autres, les routes `/v1/admin/*` répondent comme si elles n'existaient pas.

## Désigner un administrateur

Le rôle est dans la base (`users.is_admin`), vérifié à chaque requête. Pour qu'un compte le reçoive à sa prochaine connexion, ajouter dans `platform_admins` l'empreinte SHA-256 de son adresse en minuscules ; aucune adresse n'est enregistrée ni écrite dans le code. Retirer le rôle : remettre `users.is_admin` à `false` et supprimer l'empreinte.

## Ce qu'on peut faire

| Rubrique | Actions |
|---|---|
| Accueil | chiffres du jour, inscriptions sur 14 jours |
| Comptes | chercher, offrir ou retirer Premium, déconnecter les appareils, suspendre, rétablir |
| Signalements | ignorer, retirer la publication publique, suspendre |
| Canaux et groupes | vérifier, suspendre, rétablir |
| Premium | prix des abonnements, codes cadeaux, derniers paiements |
| Annonces | publier à tous pour 1, 3 ou 7 jours, retirer |
| Réglages et services | ouvrir ou fermer inscriptions, directs, réunions, paiements ; état des services |
| Journal | chaque décision, avec sa date, gardée un an |

## Limites

L'administration ne lit aucun contenu chiffré : le serveur ne le peut pas. Les écrans d'administration sont en français.
