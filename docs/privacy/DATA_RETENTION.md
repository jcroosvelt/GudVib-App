# Matrice de rétention

Valeurs initiales, appliquées par `gudvib_purge_expired()` (toutes les 60 s par défaut)
pour les lignes à échéance. Aucune donnée d'utilisateur réel n'est encore collectée.

| Donnée | Durée par défaut |
|---|---|
| Messages chiffrés, modifications, pièces jointes | 30 jours |
| Accusés de livraison / de lecture | 30 jours / 7 jours |
| Uploads non terminés | 1 heure |
| Statuts / vues | 24 heures (7 jours au plus) / 48 heures |
| Signalisation d'appel / historique d'appel | 2 minutes / 30 jours |
| Réunions (code, organisateur, exclus) | 24 heures |
| Présence / saisie | 60 secondes / 10 secondes |
| Invitations / événements de groupe | 7 jours / 90 jours |
| Jetons de push | 90 jours |
| Sessions | jusqu'à leur échéance (fixée au Lot 3) |
| Événements de sécurité / santé technique | 90 jours / 14 jours |
| Signalements / journal d'administration | 365 jours |
| Exports / suivi des suppressions | 7 jours / 90 jours |
| Compte, profil, réglages, appareils | jusqu'à suppression du compte (cascade) |

## Points ouverts
- La durée des messages (30 jours côté serveur) est un choix produit à confirmer.
- La purge des **objets** médias doit précéder celle des lignes (Lot 5).
- Sauvegardes : la restauration à un instant donné de Neon conserve des données
  supprimées pendant sa fenêtre ; à documenter dans la politique publique.
- Exécuter la purge aussi depuis une tâche planifiée si l'API peut être mise en veille.
- Suppression de compte (Lot 10) : immédiate. Restent une coquille sans donnée
  personnelle (identifiant aléatoire) dans les groupes quittés, le pseudo réservé
  30 jours et la trace de la suppression (90 jours).
- Une archive chiffrée ou un fichier déjà reçu par un contact reste sur son appareil.
