# Lot 0 — Audit du dépôt (26 décembre 2026)

## État trouvé

Un seul commit (`Initial commit`) contenant un `README.md` d'une ligne. Aucun code,
aucune CI, aucune base, aucune fonctionnalité à préserver. Aucun secret dans l'historique.

## Sources

Master Prompt V3 (spécification de référence, fournie hors dépôt) et deux images de logo,
copiées dans `docs/brand/`.

## Risques principaux

| Risque | Impact | Traitement |
|---|---|---|
| Bibliothèque E2EE mûre et sous licence compatible pour Flutter (Android **et** Web) | Bloque les Lots 4 à 7 | Prototype au début du Lot 4 — [ADR 0005](decisions/0005-e2ee.md) |
| Licence AGPL de libsignal | Peut obliger à publier le code source | Décision du propriétaire avant tout usage |
| Sans numéro de téléphone, spam et comptes jetables | Abus, usurpation | Limites par action, blocage, signalement (Lots 2 et 3) |
| Perte de tous les appareils = perte des clés | Perte d'historique | Récupération chiffrée à concevoir (Lot 9) |
| Métadonnées visibles du serveur (qui parle à qui, quand) | Vie privée | Minimisation et rétention courte ; limite à publier |
| Appels via SFU : DTLS-SRTP n'est pas de l'E2EE | Fausse promesse possible | Chiffrement de trames côté client à évaluer — [ADR 0007](decisions/0007-calls-and-media-providers.md) |
| Périmètre très large | Délais | Lots verticaux, rien de « fini » sans preuve |

## Priorités

1. Fondations (Lot 1). 2. Authentification et profil (Lot 2). 3. Appareils et sessions
(Lot 3). 4. Prototype E2EE (Lot 4) avant toute fonction de messagerie.

## Ce qu'il faut du propriétaire avant le Lot 2

- Un projet Google Cloud avec des identifiants OAuth (client Web pour l'audience serveur,
  client Android avec l'empreinte SHA-1 de la clé de signature).
- La confirmation de l'identifiant d'application `com.gudvib.app` (définitif une fois publié).
- Un projet Neon (environnements dev / staging / prod) et un hébergeur pour l'API en HTTPS.

## Conventions

Branches courtes et revue avant fusion ; commits cohérents ; identifiants de code en
anglais, documentation et interface en français (interface aussi en anglais) ; migrations
SQL en ajout seul une fois déployées ; aucune fonction marquée DONE sans test.
