# ADR 0001 — Monorepo

**Statut : accepté.** Application, API, contrats et documentation dans un dépôt, avec la
structure de la section 6 de la spécification.

Écarts : les workflows sont dans `.github/workflows/` (GitHub ne lit que ce dossier, et
non `infra/github-actions/`) ; les migrations sont dans `services/api/migrations/` ;
`shared_models`, `deployment` et `monitoring` seront créés quand ils auront un contenu.
