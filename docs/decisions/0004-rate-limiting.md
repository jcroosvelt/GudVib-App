# ADR 0004 — Limitation de débit

**Statut : accepté pour le Lot 1, à revoir au Lot 3.** Limite globale en mémoire
(`@nestjs/throttler`) : suffisante pour une seule instance. Avant de passer à plusieurs
instances ou d'ouvrir l'authentification, il faut un stockage partagé (Redis, ou la table
`rate_limit_counters`) et des limites par compte, appareil et action.
`TRUST_PROXY_HOPS` doit refléter le nombre réel de proxys, sinon la limite peut être
contournée ou partagée entre tous les clients.
