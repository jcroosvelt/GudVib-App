# GudVib

Messagerie instantanée axée sur la confidentialité — Flutter, NestJS, PostgreSQL (Neon).
*Bonnes vibes, bonnes discussions.*

> **État : fondations (Lots 0 et 1).** Il n'y a pas encore de connexion, de messagerie
> ni de chiffrement de bout en bout. Ne pas diffuser comme messagerie sécurisée.
> Détail vérifiable : [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md).

## Organisation

| Dossier | Contenu |
|---|---|
| `apps/mobile` | Application Flutter (Android, Web) |
| `services/api` | API NestJS et migrations SQL |
| `packages/api_contracts` | Contrat OpenAPI généré |
| `infra` | PostgreSQL local, scripts de compilation |
| `.github/workflows` | CI |
| `docs` | Architecture, sécurité, vie privée, exploitation |

## Démarrer

Prérequis : Node ≥ 22.12, pnpm 10, Flutter 3.50.4, Docker (ou PostgreSQL ≥ 16).

```bash
# 1. Base de données
docker compose -f infra/docker-compose.yml up -d

# 2. API
cp .env.example services/api/.env
cd services/api
pnpm install
set -a; . ./.env; set +a
pnpm migrate:up
pnpm build && pnpm start:prod        # http://localhost:3000/docs

# 3. Application (autre terminal)
cd apps/mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000   # émulateur Android
```

Sans `API_BASE_URL`, l'application démarre et indique qu'aucun serveur n'est configuré.
Les versions release n'acceptent que HTTPS.

## Vérifier

```bash
cd services/api && pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm test:e2e
cd apps/mobile  && flutter analyze && flutter test
```

Les APK se compilent hors de GitHub et s'y font signer : [docs/runbooks/apk.md](docs/runbooks/apk.md).

`pnpm test:e2e` exige une base **jetable** déjà migrée dans `DATABASE_URL`.

## Mode démo

Pour voir les écrans avec un contenu fictif, sans serveur :

```bash
cd apps/mobile && flutter run --dart-define=GUDVIB_DEMO=true
```
