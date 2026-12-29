# Paiement de Premium (Plop Plop)

Documentation du prestataire : <https://plopplop.solutionip.app/paiement-doc>.

## Fonctionnement

1. L'application nomme une offre et un moyen de paiement : carte (en premier), MonCash, NatCash ou Kashpaw.
2. Le serveur fixe le prix (table `premium_plans`), crée la commande et demande la page de paiement (`api/paiement-marchand`).
3. La personne paie sur la page de Plop Plop. GudVib ne voit aucun numéro de carte ou de compte.
4. Le serveur confirme auprès de Plop Plop (`api/paiement-verify`) : c'est la seule chose qui donne Premium, une fois par commande. Une commande non confirmée est redemandée à chaque ouverture pendant deux jours.

Le paramètre `lien_retour` reçu par le navigateur n'est jamais utilisé comme preuve.

## Réglages

| Réglage | Où | Rôle |
|---|---|---|
| `PLOPPLOP_CLIENT_ID` | variables du projet Vercel `gudvib-api` | identifiant marchand ; absent : paiement fermé |
| lignes de `premium_plans` | base Neon | offres et prix en gourdes (20 au minimum) ; aucune : paiement fermé |

État : `GET /v1/health/payments`.

## Compte marchand partagé avec d'autres sites

- Toute référence créée par GudVib commence par `GUDVIB-` : c'est ainsi qu'on reconnaît ses paiements dans l'espace marchand et les relevés.
- GudVib ne confirme que les références qu'il a lui-même créées : un paiement d'un autre site n'active rien.
- `lien_retour` et `webhook_url` sont réglés pour tout le compte. Ne pas les changer pour GudVib, qui n'en a pas besoin : l'application redemande l'état de la commande à Plop Plop. Si un autre site reçoit les notifications, il doit ignorer les références `GUDVIB-`. Le payeur peut arriver sur la page de retour de cet autre site ; il lui suffit de revenir dans l'application.

## Ce que Premium ouvre

Badge, fichiers jusqu'à 250 Mo, broadcast sans limite, statuts jusqu'à 7 jours, polices, dégradés et animations. La taille des fichiers est contrôlée par le serveur ; les autres ouvertures sont faites par l'application.

## Limites

- Pas d'environnement d'essai chez le prestataire : le premier paiement réel sert d'essai (20 gourdes au minimum).
- La carte est débitée en dollars, à un taux que la documentation ne donne pas ; le montant des paiements par carte n'est donc pas comparé.
- Pas de renouvellement automatique ni de remboursement depuis l'application.
- Google Play impose sa propre facturation pour les abonnements vendus dans une application qu'il distribue.
