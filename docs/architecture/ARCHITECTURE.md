# Architecture

## Vue d'ensemble (réalisé)

```mermaid
flowchart LR
  A[Application Flutter] -- "HTTPS REST /v1" --> B[API NestJS]
  B -- "SQL / TLS" --> C[(PostgreSQL / Neon)]
```

## Cible (Lots suivants)

WebSocket authentifié (Lot 5), stockage objet compatible S3/R2 pour les médias chiffrés
(Lot 5), TURN/SFU pour les appels (Lot 8, [ADR 0007](../decisions/0007-calls-and-media-providers.md)), FCM/APNs à charge utile neutre (Lot 8).

## Application (`apps/mobile/lib`)

- `app/` : démarrage, routeur (GoRouter), thème, coquille à 4 onglets et menu latéral.
- `core/` : configuration, client HTTP, composants partagés.
- `features/<nom>/{presentation,domain,data}` : les couches sont créées quand la
  fonctionnalité en a besoin.
- `l10n/` : français (référence) et anglais.
- Gestion d'état : Riverpod ([ADR 0002](../decisions/0002-riverpod.md)).

## API (`services/api/src`)

- `config/` : variables d'environnement validées au démarrage.
- `database/` : pool PostgreSQL et tâche de rétention.
- `common/` : erreurs uniformes, journal sans données personnelles.
- `modules/` : un dossier par domaine ; aujourd'hui `health` et `meta`.
- `setup.ts` : durcissement HTTP partagé par le serveur et les tests.

## Accès aux données

Seule l'API accède à la base ; les clients n'ont jamais de connexion SQL. Chaque route
touchant des données d'un utilisateur devra vérifier l'appartenance côté serveur
(Lot 2 et suivants) ; aucune route actuelle n'expose de données personnelles.
En production : un rôle propriétaire pour les migrations, un rôle applicatif limité à
`SELECT/INSERT/UPDATE/DELETE` pour l'API (voir [runbook](../runbooks/database.md)).

## Schéma

48 tables, décrites et dessinées dans [DATABASE.md](DATABASE.md). Les tables des lots
futurs existent mais aucun code ne les utilise encore ; leurs colonnes pourront évoluer
par de nouvelles migrations, en particulier après le choix du protocole E2EE.
