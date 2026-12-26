# Runbook — incident de sécurité

1. Confiner : couper la route ou le service concerné.
2. Renouveler les secrets touchés (base, puis hébergeur).
3. Si des sessions sont exposées (Lot 3) : révoquer les familles de jetons et
   incrémenter `users.security_version`.
4. Conserver les journaux utiles, sans y ajouter de données personnelles.
5. Informer les personnes et autorités selon les obligations légales applicables.
6. Rédiger le retour d'expérience et ajouter un test qui reproduit la faille.
