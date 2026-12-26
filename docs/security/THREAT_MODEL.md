# Modèle de menace (initial)

À réviser à chaque lot. Aucune revue indépendante n'a eu lieu.

## Actifs
Contenu des messages et médias, clés privées, jetons de session, identité (lien Google),
graphe relationnel et horaires, disponibilité du service.

## Adversaires
Observateur réseau ; utilisateur malveillant (spam, harcèlement, énumération,
usurpation) ; attaquant de l'API ; fuite de la base ; opérateur ou hébergeur curieux ;
voleur d'appareil ; dépendance compromise.

## Menaces et état des protections

| Menace | Protection en place | Reste à faire |
|---|---|---|
| Écoute réseau | HTTPS exigé par l'app en release ; TLS exigé vers la base en production | TLS de l'hébergement (déploiement) |
| Injection SQL | Requêtes paramétrées, validation stricte | Revue à chaque route |
| Entrées abusives | Taille limitée, paramètres inconnus refusés | Médias (Lot 5) |
| Force brute, abus | Limite globale par IP | Limites par compte et action (Lot 3) |
| Fuite par les journaux | Ni IP, ni en-têtes, ni requête, ni corps | Vérifier les journaux de l'hébergeur et de Neon |
| Origines Web hostiles | CORS à liste exacte, en-têtes Helmet | CSP de l'application Web |
| Fuite de la base | Aucune colonne de contenu en clair | E2EE (Lot 4) ; jetons de push à chiffrer (Lot 8) |
| Sauvegarde de l'appareil | `allowBackup=false` sur Android | Stockage sécurisé des jetons et clés (Lot 3) |
| Usurpation de compte | — | OIDC vérifié côté serveur, rotation des jetons (Lots 2-3) |
| Substitution de clé par le serveur | — | Transparence / vérification des clés (Lot 4) |
| Dépendances | Versions verrouillées, audit et scan en CI | Suivi des alertes |

## Limites à dire aux utilisateurs
Même avec l'E2EE, le serveur connaîtra les comptes, les membres des conversations, les
horaires et les tailles. Un appareil compromis expose son contenu.
