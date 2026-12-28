# Déploiement

**Rien n'est déployé à ce jour.** Installation prête pour un serveur Ubuntu :
[infra/server/README.md](../infra/server/README.md). Étapes générales :

1. Neon : un projet ou une branche par environnement (dev, staging, prod). Utiliser
   l'URL avec `sslmode=require`.
2. Migrations, avec le rôle propriétaire : `DATABASE_URL=… pnpm migrate:up`
   (depuis `services/api`), avant de publier la nouvelle version de l'API.
3. API : `docker build -t gudvib-api services/api`, variables de `.env.example`
   fournies par le gestionnaire de secrets de l'hébergeur, TLS devant l'API,
   `NODE_ENV=production`, `ENABLE_API_DOCS=false`, `TRUST_PROXY_HOPS` exact.
4. Sondes : `/v1/health/live` (processus), `/v1/health/ready` (base).
5. Application : voir [runbooks/apk.md](runbooks/apk.md) (compilation ici, signature
   par GitHub Actions). La clé de signature reste à créer par le propriétaire.

Le pipeline de déploiement avec approbation de la production reste à créer (Lot 12).
