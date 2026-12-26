# ADR 0006 — Valeurs par défaut protectrices

**Statut : accepté.** Accusés de lecture, indicateur de saisie et présence désactivés ;
aperçu des notifications masqué ; aucune adresse e-mail, IP ou géolocalisation dans le
schéma. Découverte par pseudo et invitations ouvertes par défaut (l'utilisateur peut les
restreindre), avatar public, bio et statuts réservés aux contacts.

Écart avec une conception « tout en base » : saisie, présence et signalisation ont des
tables à TTL court ; si la charge le justifie, elles pourront passer en mémoire ou Redis.
