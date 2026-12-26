# Rapport de sécurité initial — Lots 0 et 1

**Portée :** auto-contrôle par l'auteur du code. **Ce n'est pas un audit indépendant.**

| Contrôle | Résultat |
|---|---|
| Tests des en-têtes, CORS, validation, taille, débit, journaux | Passent (`services/api/test`) |
| `pnpm audit` (API) | Aucune vulnérabilité connue au 26/12/2026 |
| Dépendances Dart (OSV) | Non vérifié localement ; exécuté par la CI |
| Recherche de secrets (gitleaks) | Exécutée par la CI |
| E2EE, authentification, appareils | **Non implémentés** |

Avant toute diffusion publique : revue indépendante du protocole E2EE, du modèle de
menace, de l'authentification, des appareils et de la rétention (section 19).
