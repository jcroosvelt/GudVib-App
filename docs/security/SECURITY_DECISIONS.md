# Décisions de sécurité

| Décision | Raison |
|---|---|
| Configuration validée au démarrage, erreurs sans valeurs | Échouer tôt sans divulguer de secret |
| CORS fermé par défaut, joker interdit | Pas d'accès Web implicite |
| Réponses d'erreur uniformes, sans détails internes | Limiter la reconnaissance |
| Journal : route, statut, durée, identifiant aléatoire | Minimisation |
| Aucun e-mail stocké ; `sub` Google seul | L'e-mail n'est pas nécessaire au service |
| Jetons de rafraîchissement stockés hachés (schéma prêt) | Une fuite de base ne donne pas de session |
| Pas de signature release avec la clé de debug | Éviter de distribuer un binaire mal signé |
| HTTP en clair uniquement dans les builds de debug | Développement local |
