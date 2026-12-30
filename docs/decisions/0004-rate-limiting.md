# ADR 0004 — Limitation de débit

**Statut : accepté pour le Lot 1, à revoir au Lot 3.** Limite globale en mémoire
(`@nestjs/throttler`) : suffisante pour une seule instance. Avant de passer à plusieurs
instances ou d'ouvrir l'authentification, il faut un stockage partagé (Redis, ou la table
`rate_limit_counters`) et des limites par compte, appareil et action.
`TRUST_PROXY_HOPS` doit refléter le nombre réel de proxys, sinon la limite peut être
contournée ou partagée entre tous les clients.

**Mise à jour (28/12/2026).** Avec plusieurs instances (`SHARED_STATE`, activé sur
Vercel), les compteurs passent par la table `rate_limit_counters` (empreinte à clé,
jamais d’adresse), les nouvelles entre serveurs par `LISTEN/NOTIFY` de PostgreSQL, et
l’effacement des données expirées par les requêtes (au plus une fois par heure) et
par `GET /v1/maintenance` (tâche quotidienne, `CRON_SECRET`).

**Mise à jour (28/12/2026, déploiement).** La bibliothèque `@nestjs/throttler` est en
CommonJS et Vercel ne pouvait pas la charger. Elle est remplacée par
`src/common/rate-limit.ts` : mêmes limites, par adresse et par route.

**Mise à jour (30/12/2026, essais de foule).** Les clients d'un même opérateur mobile, ou les
téléphones d'un même Wi-Fi, montrent souvent la même adresse : à 50 personnes, des
inscriptions étaient refusées. Une requête portant un jeton d'accès valide est désormais
comptée par compte ; avant la connexion, par adresse (connexion Google : 120 par minute ;
renouvellement de session : 600). Essai : `test/crowd.e2e-spec.ts` (`CROWD=100`).
