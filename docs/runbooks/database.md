# Runbook — base de données

## Migrations
`pnpm migrate:up` applique ; `pnpm migrate:down` annule la dernière. L'annulation
**détruit les données** des tables concernées : jamais en production sans sauvegarde.
Ne pas modifier une migration déjà déployée : en ajouter une nouvelle.

## Rôle applicatif (production)
```sql
CREATE ROLE gudvib_app LOGIN PASSWORD '<secret>';
GRANT USAGE ON SCHEMA public TO gudvib_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO gudvib_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO gudvib_app;
```

## Restauration (à tester avant la release)
Créer une branche Neon à l'instant voulu, vérifier, puis basculer l'API dessus.

## Purge bloquée
Exécuter `SELECT gudvib_purge_expired();` et surveiller l'avertissement `Purge failed`.
