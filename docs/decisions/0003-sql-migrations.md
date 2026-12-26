# ADR 0003 — SQL explicite, sans ORM

**Statut : accepté.** `pg` avec requêtes paramétrées et `node-pg-migrate` avec des
fichiers SQL. Les contraintes, index et la fonction de rétention sont lisibles et
auditables. Coût : pas de types générés ; les requêtes sont typées à la main et couvertes
par des tests sur une base réelle.
