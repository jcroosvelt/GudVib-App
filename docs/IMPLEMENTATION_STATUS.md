# État d'avancement

Mis à jour le 26/12/2026. DONE = relié à ce qui doit l'être **et** vérifié.

## Lot 0 — Audit : DONE
[Audit](AUDIT_LOT0.md), [architecture](architecture/ARCHITECTURE.md), [décisions](decisions/),
[modèle de menace](security/THREAT_MODEL.md).

## Lot 1 — Fondations : DONE, avec les réserves ci-dessous

| Élément | Preuve |
|---|---|
| Coquille Flutter, 4 onglets, menu, thème, FR/EN, accessibilité | `flutter test` (16 tests), `flutter analyze` sans remarque |
| Écran Informations relié à l'API | Tests des états ; essai Web réel contre l'API et PostgreSQL |
| APK Android (debug, test, release non signé) | Compilés ; **non essayés sur un appareil ou un émulateur** |
| API NestJS : santé, compatibilité, durcissement | 9 tests unitaires, `test/api.e2e-spec.ts` sur PostgreSQL 16 |
| 48 tables, rétention, documentation | `test/schema.e2e-spec.ts` ; montée, descente complète, remontée |
| Image Docker de l'API | Construite et `/v1/health/ready` vérifié |
| Contrat OpenAPI | `packages/api_contracts/openapi.json` |
| CI | `.github/workflows/ci.yml` — voir l'onglet Actions pour le résultat |

Réserves :
- **Neon** : aucune base Neon créée ni migrée ; tests sur PostgreSQL local (16) et CI (17).
- **Signature APK** : `sign-apk.yml` écrit, **jamais exécuté** (clé à créer, [runbook](runbooks/apk.md)).
- **iOS** : non généré.
- Splash : écran natif Android seulement ; la reprise de session viendra au Lot 2.

## Lots 2 à 12 : NON COMMENCÉS

| Lot | Contenu | Bloqué par |
|---|---|---|
| 2 Auth / profil | Google, pseudo, confidentialité | Identifiants OAuth Google (propriétaire) |
| 3 Appareils / sécurité | Sessions, rotation, révocation | Lot 2 |
| 4 Socle E2EE | [ADR 0005](decisions/0005-e2ee.md) | Choix de licence et prototype |
| 5 à 7 | Discussions, groupes, statuts | Lot 4, stockage S3/R2 |
| 8 Appels | [ADR 0007](decisions/0007-calls-and-media-providers.md) | Compte fournisseur |
| 9 à 12 | Multi-appareils, vie privée, bêta, release | Lots précédents |
