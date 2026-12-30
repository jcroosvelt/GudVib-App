# API

Contrat de référence : [`packages/api_contracts/openapi.json`](../../packages/api_contracts/openapi.json).
Interface Swagger sur `/docs` quand `ENABLE_API_DOCS=true`.

## Routes disponibles

| Route | Rôle | Limite |
|---|---|---|
| `GET /v1/health/live` | Le processus répond | aucune |
| `GET /v1/health/ready` | Base joignable et migrée (sinon 503) | aucune |
| `GET /v1/meta/compatibility?platform=&version=` | Version cliente prise en charge ? | globale |
| `GET`, `PUT`, `DELETE /v1/me/backup` | Copie chiffrée de l’historique (1 Mio), illisible par le serveur | 20/min |
| `GET /v1/me/export` | Copie des données du compte, sans secret | 3/min |
| `POST /v1/me/delete` | Suppression définitive du compte (pseudo et code) | 5/min |

Aucune route d'authentification, de profil ou de messagerie n'existe encore, et il n'y a
pas encore de WebSocket.

## Conventions

- Préfixe de version `/v1`.
- Erreurs : `{"error":{"status":400,"code":"bad_request","details":[…]}}`.
- Paramètres inconnus refusés ; corps JSON limité à 100 Ko.
- Chaque réponse porte `x-request-id`.
- Limite globale : `RATE_LIMIT_PER_MINUTE` par route et par compte (par adresse IP avant la
  connexion), comptée en mémoire sur un seul serveur, dans la base sur plusieurs.
