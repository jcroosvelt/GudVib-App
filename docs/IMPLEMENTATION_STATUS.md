# État d'avancement

Mis à jour le 29/12/2026. Le suivi détaillé des demandes, avec ce qui reste, est dans [DEMANDES.md](DEMANDES.md) ; des passages ci-dessous datent du 26 au 28/12. DONE = relié à ce qui doit l'être **et** vérifié.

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
- **Neon** : projet `gudvib` (PostgreSQL 17, us-east-1) créé le 26/12/2026, migrations 0001–0007 appliquées (48 tables, mêmes colonnes, index, contraintes et déclencheurs qu'en local). Aucune API déployée ne l'utilise encore ; rôle applicatif à privilèges limités à créer.
- **Signature APK** : `sign-apk.yml` écrit, **jamais exécuté** (clé à créer, [runbook](runbooks/apk.md)).
- **iOS** : non généré.
- Splash : écran natif Android seulement ; la reprise de session viendra au Lot 2.

## Lot 2 — Auth / profil : IN PROGRESS

Codé et testé en local (détails plus bas) : connexion Google, pseudo, profil
(nom, biographie, changement de pseudo tous les 30 jours, ancien pseudo réservé),
réglages de confidentialité, recherche par pseudo et profil public, blocage.
Écrans : accueil, pseudo, modification du profil, confidentialité, recherche.

Il manque : un essai avec Google (identifiants OAuth, propriétaire), la photo de
profil (stockage S3/R2), le `nonce` Google, le signalement. « Contacts seulement »
masque à tous tant que les contacts n'existent pas.

## Lot 3 — Appareils / sécurité : IN PROGRESS

Codé et testé en local : liste des appareils connectés, déconnexion immédiate d'un
appareil ou de tous les autres, journal d'activité du compte, retour à l'écran de
connexion quand la session est fermée ailleurs. Déjà en place : rotation des
jetons, détection de réutilisation, coffre sécurisé, limites de débit par adresse.

Ajouté le 26/12/2026 : vérification en deux étapes (code à 4 chiffres) et
verrouillage par code ou biométrie.

Il manque : notification des autres appareils (push), limites par compte.

## Lot 4 — Socle de chiffrement : IN PROGRESS

MLS avec OpenMLS ([ADR 0005](decisions/0005-e2ee.md)). Fait et testé sur cette
machine : création d'identité, paquets de clés, groupe, ajout, retrait, chiffrement,
refus d'un rejeu et d'une clé substituée (`packages/crypto`, 3 tests Rust) ; appel
depuis Dart avec la vraie bibliothèque (`test/crypto_test.dart`) ; publication et
distribution des clés publiques (`GET/PUT /v1/me/device/keys`,
`POST /v1/users/{pseudo}/key-packages`, `test/keys.e2e-spec.ts`). La bibliothèque se
compile pour Android arm64 et pour le Web (vérifié dans Chromium).

**Pas encore fait :** essai sur un vrai téléphone ; échange de messages par le serveur
(Lot 5) ; écran du numéro de sécurité ; journal de transparence des clés ; revue de
sécurité indépendante.

## Lot 5 — Discussions : IN PROGRESS

Messages texte à deux, chiffrés de bout en bout. Testé : le relais sur PostgreSQL
(`test/chats.e2e-spec.ts`), deux et trois appareils avec la vraie bibliothèque
(`test/messaging_test.dart` : réponse, ajout d'un appareil, retrait d'un appareil
déconnecté, premiers messages croisés), et le 26/12/2026 un essai à la main dans
Chromium : deux comptes, serveur local, connexion Google **simulée**.

Fonctionnement : le serveur ordonne les changements de groupe (un par époque), garde
chaque message jusqu'à réception (30 jours au plus) puis l'efface ; l'historique
reste sur l'appareil. Tant que l'application est ouverte, elle garde une
requête en attente sur le serveur (25 secondes au plus), qui répond dès qu'un message
arrive : de 0,4 à 0,8 seconde entre deux Chromium et un serveur local le 26/12/2026.
Le réveil est tenu en mémoire : avec plusieurs serveurs, un appareil relié à un autre
serveur n'est prévenu qu'à la fin de son attente. L'hébergeur devra accepter des
requêtes de 25 secondes. Application fermée : rien n'arrive sans les notifications.

Options ajoutées le 26/12/2026 : émoticônes, réponse à un message, recherche dans
une discussion, messages éphémères (24 h, 7 jours, 90 jours), thème par discussion,
épinglage d’un message ou d’une discussion, favoris, suppression pour soi, effacement,
export en texte (presse-papiers), blocage, gestion du stockage, langues français,
anglais, espagnol et portugais. Épingles, favoris et thèmes restent sur l’appareil.
Les traductions espagnole et portugaise n’ont pas été relues par un locuteur natif.

Accusés, réactions, modification et suppression pour tout le monde (26/12/2026) :

- Ce sont des messages chiffrés comme les autres : le serveur ne sait pas les
  distinguer d’un message.
- Une coche : parti ; deux coches : arrivé ; deux coches bleues : lu. La lecture
  n’est signalée que si le réglage « confirmations de lecture » est activé
  (désactivé par défaut).
- Seul l’auteur, identifié par le groupe chiffré, peut modifier (pendant 15 minutes,
  texte seulement) ou supprimer pour tout le monde (pendant 48 heures). Ces délais
  sont appliqués à l’envoi par l’application, pas vérifiés à la réception.
- La suppression pour tout le monde ne peut pas reprendre ce qui a été copié,
  capturé ou exporté, ni agir sur une application modifiée.
- Un accusé perdu n’est pas renvoyé : une coche peut manquer.

Testé dans `test/messaging_test.dart` avec la vraie bibliothèque, et dans deux
Chromium avec un serveur local et une connexion Google simulée (réaction,
modification, suppression, deux coches). Les coches bleues ne sont vérifiées que par
les tests. Jamais sur un téléphone.

« En train d’écrire » (26/12/2026) : seulement si le réglage « indicateur de saisie »
est activé (désactivé par défaut), vérifié aussi par le serveur. Le signal ne contient
aucun texte et n’est pas enregistré, mais il n’est pas chiffré comme un message : le
serveur sait qu’un compte écrit dans une discussion. Un appareil qui n’est pas en
attente à cet instant ne le voit pas. Vu entre deux Chromium avec un serveur local.

**Pas encore fait :** notifications ; médias partagés ; photos et fichiers ; réponse depuis une notification.

Messages vocaux (26/12/2026) : sans limite de durée, envoyés en parties chiffrées
(migration 0007, sans stockage de fichiers), gardés chiffrés sur l’appareil. Essayés dans
Chromium avec un micro simulé ; **jamais sur un téléphone**, et la compilation
Android avec les nouveaux modules de micro et de lecture n’est pas vérifiée. 
Limites : historique gardé dans le coffre de l’appareil (à remplacer par une base
locale chiffrée) ; un arrêt au milieu d’une réception peut perdre le message en
cours ; un nouvel appareil ne reçoit les messages qu’après que le correspondant a
écrit.

## Fonds d’écran et modes clair / sombre (26/12/2026)

Motif fourni par le propriétaire (logo retiré du motif), blanc en mode clair et noir
en mode sombre : connexion, chargement et discussions. Le mode suit l’appareil, ou se
choisit dans Paramètres, Apparence. L’écran de lancement Android a les mêmes fonds
(**jamais compilé ni vu sur un téléphone**).

## Demandes du propriétaire à connecter (26/12/2026)

Architecture : [UPCOMING_FEATURES](architecture/UPCOMING_FEATURES.md). Écrans en mode
démo seulement : galerie, document, position, médias partagés, diffusion, création
de statut, direct (liste sous les statuts), comptes multiples ; menu de pièces jointes et barre de saisie proches de WhatsApp. Fait pour de vrai (sans essai sur téléphone ni revue indépendante) : vérification en deux
étapes (lot 3, migration 0008), vocaux sans limite, verrouillage par code ou biométrie de
l’application et de discussions, profil au toucher d’une photo dans la liste.

## Lot 6 — Groupes : CODÉ ET TESTÉ EN LOCAL, essai réel en attente

Fait et testé (serveur : tests avec PostgreSQL réel ; application : tests avec le
chiffrement réel et un relais simulé ; parcours à trois navigateurs avec un serveur
local et une connexion Google simulée) :

- création en deux étapes (membres, puis nom et photo), ajout, retrait, départ,
  rôles propriétaire / administrateur / membre ;
- ajout direct si la personne l’autorise, sinon invitation à accepter ou refuser
  (7 jours, annulable) ; « personne » dans la confidentialité refuse les deux ;
- chiffrement MLS de groupe : le nom, la photo et les messages sont illisibles pour
  le serveur ; un membre retiré ne reçoit plus rien et la clé change avant l’envoi
  suivant ; un nouveau membre ne lit pas l’historique ;
- photo de groupe : carré JPEG de 320 px, sans les données de la prise de vue,
  envoyé chiffré (sans R2) ;
- réglages des administrateurs : les membres peuvent écrire, ajouter des membres,
  changer le nom et la photo. L’ajout est contrôlé par le serveur ; l’écriture, le
  nom et la photo sont contrôlés par chaque appareil, le serveur ne pouvant pas
  distinguer les messages (les réactions restent ouvertes à tous) ;
- coches : « distribué » puis « lu » quand tous les membres l’ont été ;
- page « Infos du groupe » avec épinglage, favori et verrouillage ;
- 32 membres au plus dans cette version.

Limites :

- après acceptation d’une invitation, l’accès chiffré attend qu’un membre soit en
  ligne (ou écrive, ou ouvre le groupe) ;
- serveur non déployé et connexion Google réelle non configurée : rien essayé sur
  téléphone ;
- migration `0010` appliquée à la base Neon.

Relèvent d’autres lots : fichiers et médias (5), statuts de groupe (7), appels de
groupe (8), notifications (5, Firebase).

## Lot 7 — Statuts : CODÉ ET TESTÉ EN LOCAL (stockage R2 à brancher)

Un statut voyage comme un message, chiffré de bout en bout : une copie par contact, ou
une dans le groupe. Les photos et vidéos sont chiffrées sur l'appareil puis stockées
(voir [STORAGE_R2.md](STORAGE_R2.md)) ; en ligne, il manque seulement R2.

Fait : statuts texte, vocaux (une minute), photo et vidéo (cinq minutes) avec légende,
téléchargement si l'auteur l'autorise, statuts de groupe, bande en haut des Discussions
et des Groupes, « J'aime », réponse privée, repartage, suppression chez les
destinataires, « Vu par », choix des destinataires. Photos et vidéos aussi dans les
conversations. Essayé entre Chromium.

Limites connues :
- R2 jamais essayé avec un vrai bucket ; 100 Mo au plus. Galerie intégrée, compression
  des vidéos et lecture pendant le téléchargement codées pour Android, jamais essayées.
- L'interdiction de télécharger est appliquée par l'application : une capture d'écran ou
  une application modifiée la contourne.
- Un contact est une personne à qui l'on a écrit depuis cet appareil. Le choix des
  destinataires reste sur l'appareil.
- Une vue n'est signalée que si les accusés de lecture sont activés ; un « J'aime » l'est
  toujours. Dans un groupe, les appareils de tous les membres les reçoivent.
- Qui devient contact après la publication ne reçoit pas le statut.
- Statuts Premium de 7 jours : plus tard. Jamais essayé sur un téléphone.

## Lot 8 — Appels : CODÉ ET TESTÉ EN LOCAL, serveur et essai réel en attente

Fait : appels audio et vidéo à deux depuis une discussion ou l'onglet Appels, écran
d'appel entrant, répondre, refuser, raccrocher, micro, caméra, haut-parleur et
changement de caméra (mobile), historique, trace dans la discussion, réunions de groupe.
Son et image chiffrés de bout en bout (voir
[COMMUNICATION](architecture/COMMUNICATION.md)). Essayé entre deux Chromium avec un
serveur LiveKit local.

Reste, et dépend du propriétaire : clés LiveKit et serveur de l'API en ligne ;
notifications push (Firebase) pour sonner application fermée ; essai sur téléphone.
Ajouté le 28/12/2026 : sonnerie à l’arrivée d’un appel et tonalité pour l’appelant.

## Réglages de confidentialité, stockage et médias (26/12/2026)

Confidentialité des groupes (qui peut m'ajouter ; accusés de lecture et indicateur de
saisie propres aux groupes), durée de conservation des messages vocaux, page Stockage
(vocaux et messages par discussion, libération de place). Les photos et vidéos
sont comptées et peuvent être effacées depuis la page Stockage.

## Lots 8 à 12

| Lot | Contenu | Bloqué par |
|---|---|---|
| 8 Appels | Appels à deux et réunions chiffrés codés (voir ci-dessus) | Compte LiveKit, serveur en ligne |
| 9 Multi-appareils | Codé (ci-dessous) | Serveur en ligne, essai réel |
| 10 Vie privée | Codé (ci-dessous) | Serveur en ligne, essai réel |
| 11 et 12 | Bêta, release | Lots précédents |

## Lot 9 — Multi-appareils : CODÉ ET TESTÉ EN LOCAL

Ajout d’un appareil (connexion, code à 4 chiffres s’il est activé, entrée dans les
conversations MLS), alerte sur les appareils déjà connectés (« C’est moi » ou
déconnecter), liste et révocation (lot 3), et sauvegarde chiffrée de l’historique :
clé aléatoire de 256 bits montrée une fois à l’utilisateur, AES-256-GCM sur
l’appareil, une copie par compte sur le serveur (`/v1/me/backup`, 1 Mio au plus, les
plus anciens messages laissés de côté au-delà), une fois par jour, restauration par
fusion. Sans la clé, personne ne peut l’ouvrir.

Limites : ni photos, ni vidéos, ni vocaux, ni messages éphémères dans la sauvegarde ;
l’alerte n’arrive que l’application ouverte (push à venir) ; pas de sauvegarde
iCloud ; jamais essayé sur un téléphone ; format non relu par un tiers.

**Google Drive** (29/12/2026, Android) : la même copie scellée peut être gardée dans le
dossier privé de l'application (`appDataFolder`, portée `drive.appdata`), jusqu'à
50 Mo. Changer d'emplacement écrit la nouvelle copie puis efface l'ancienne. Essayé
avec un Drive simulé seulement. Réglage côté Google Cloud : activer l'API Google
Drive et ajouter la portée `drive.appdata` à l'écran de consentement.

## Réunions (lot 8, commencé le 26/12/2026)

LiveKit, choisi par le propriétaire ; [cadrage](architecture/COMMUNICATION.md). Fait :
création et entrée par invitation, micro, caméra, partage d'écran (Web), exclusion et
fin par l'organisateur, chiffrement de bout en bout. Essayé entre trois Chromium avec
un serveur LiveKit local : vidéo reçue, mauvaise clé illisible, exclu refusé, fin
pour tous. **Jamais essayé** : LiveKit Cloud, téléphone, compilation Android avec ces
modules, réseau réel.

## Statuts : choix du propriétaire (26/12/2026)

Les statuts apparaissent en haut des Discussions et des Groupes, et les groupes en
publient aussi. Un statut disparaît après 24 heures ; une vidéo de statut dure 5
minutes au plus. Plus tard : statuts jusqu'à 7 jours avec un compte Premium. État :
voir « Lot 7 ».

## Médias : exigences du propriétaire (26/12/2026), NON COMMENCÉ

- Messages vocaux ; documents et fichiers de tout type.
- Photos et vidéos compressées en gardant une très bonne qualité et lisibilité.
- Vidéo lisible pendant le téléchargement : le fichier devra donc être chiffré par
  blocs authentifiés séparément, et non d’un seul tenant.
- Stockage : relais temporaire sur R2, à créer.

## Fichiers : modèle retenu (26/12/2026)

Choix du propriétaire : **Cloudflare R2**, sur le modèle de WhatsApp. Le téléphone
chiffre le fichier, le serveur ne le garde que le temps de la livraison (30 jours au
plus), les statuts 24 heures, la photo de profil tant qu'elle est gardée.
L'historique reste sur les téléphones. Aucun code ni espace R2 à ce jour.

## Interface en mode démo (26/12/2026)

Écrans d'après les maquettes : discussions (recherche), conversation (envoi local,
non conservé), groupes, statuts, appels, profil, paramètres, menu. Contenu fictif,
affiché seulement avec `--dart-define=GUDVIB_DEMO=true`, signalé par une fine
bande sous chaque écran. Aucun de ces écrans n'est relié à un serveur : ce ne sont
**pas** des fonctions terminées.

Les maquettes du propriétaire font foi pour la présentation. Le menu latéral suit
la maquette : sécurité, appareils connectés, stockage et signalement, demandés au
menu par le cahier des charges, sont rangés dans Paramètres. Les images de
`apps/mobile/assets/demo/` sont des dessins provisoires propres à la démo (à
retirer de la version publiée). Police du statut : Caveat (licence OFL, jointe
dans `assets/fonts/`).

Décidé par le propriétaire (26/12/2026) : les quatre onglets restent ceux du cahier
des charges (« Groupes » conservé) ; le bouton « nouveau message » ouvre les
contacts ; « GudVib Premium » est conservé (contenu à définir). À confirmer : les
compteurs abonnés / abonnements / amis, absents du cahier des charges.

## Connexion Google et pseudo (26/12/2026)

API : `POST /v1/auth/google`, `/auth/refresh`, `/auth/logout`, `GET /v1/me`,
`POST /v1/me/profile`, `GET /v1/usernames/{pseudo}/availability`. Jetons d'accès de
15 minutes, jetons de renouvellement à usage unique (un rejeu ferme la session),
seuls leurs condensats sont stockés ; aucune adresse e-mail conservée. Application :
écrans d'accueil et de pseudo, jeton gardé dans le coffre de l'appareil.

Testé avec des jetons Google signés localement et PostgreSQL local. **Jamais essayé
avec Google** : il manque les identifiants OAuth. Pour activer :
`GOOGLE_CLIENT_IDS` et `AUTH_TOKEN_SECRET` (API), `API_BASE_URL` et
`GOOGLE_SERVER_CLIENT_ID` (application). Limites : pas de `nonce` sur le jeton
Google ; version Web de la connexion non prise en charge.

## Paramètres (26/12/2026)

Onze rubriques : Compte, Discussions, Confidentialité et sécurité, Notifications,
Données et stockage, Appareils, Langue, Contrôle parental, Accessibilité, Inviter,
Aide.

- **Fonctionne** : thème général, mode de nuit, taille et couleur du texte des
  messages, touche Entrée, texte en gras, réduction des animations (réglages gardés
  sur l’appareil), invitation par pseudo (copiée), et les écrans déjà reliés au
  serveur (profil, confidentialité, appareils, sécurité, stockage, à propos).
- **Démo seulement** (aucun effet, rien d’enregistré) : notifications, sauvegarde
  Google Drive / iCloud, contrôle parental, contenu 18+, informations personnelles,
  synchronisation des contacts, aperçu des liens, auto-suppression générale,
  suppression après inactivité, fond d’écran, autocollants.
- iCloud suppose une application iOS, qui n’existe pas encore.

## Contrôle du site (27/12/2026)

- Aucun secret trouvé dans les 41 validations (gitleaks) ; `pnpm audit` sans vulnérabilité.
- Cloisonnement relu route par route ; formulaires vides ou trop longs refusés (test).
- Ajoutés : longueurs maximales des champs, page 404, `confidentialite.html`,
  `robots.txt`, `sitemap.xml`, description et aperçu de partage.
- Test : toutes les pages tiennent sur un petit écran avec texte agrandi (4 langues).
- Reste : vérifier le site publié (HTTPS, en-têtes, poids), limite de stockage par compte, boutons « bientôt » des fonctions non faites.


## Site public (28/12/2026)

À la demande du propriétaire, le site (`site/`) est en HTML et CSS seuls, sans Flutter
ni script : accueil, politique de confidentialité, page 404. Flutter ne sert plus qu’à
l’application ; sa version Web n’est plus publiée.

## Lot 10 — Vie privée : CODÉ ET TESTÉ EN LOCAL

« Mes données » (dans Confidentialité) : ce que le serveur conserve, téléchargement
des données du compte en JSON (`GET /v1/me/export`), suppression définitive
(`POST /v1/me/delete`, pseudo retapé et code à 4 chiffres s’il existe) qui efface le
compte, ses fichiers et ses discussions à deux, quitte les groupes et vide l’appareil.
Déjà en place : durées de conservation appliquées par la purge, journaux sans
contenu, adresse IP ni jeton.

Limites : pas de suppression automatique des comptes inactifs ; les sauvegardes de la
base Neon gardent un temps les données effacées ; jamais essayé sur un téléphone.

## Lot 11 — Bêta (contrôle qualité) : contrôles automatiques faits, bêta réelle en attente

Fait et rejoué à chaque envoi (CI) :

- **Accessibilité** (`apps/mobile/test/accessibility_test.dart`, mode démo, clair et
  sombre) : taille des boutons, libellés pour lecteur d’écran, contraste ; texte
  agrandi deux fois sur petit écran. Débordements corrigés (discussions, statuts,
  confidentialité, appareils, page introuvable).
- **Sécurité** (`services/api/test/security.e2e-spec.ts`) : chaque route refuse un
  inconnu hors des six routes publiques ; aucune erreur interne sur des entrées
  piégées. Défaut corrigé : un caractère nul provoquait une erreur 500 sur quatre
  routes.
- **Charge** (`services/api/test/load.e2e-spec.ts`) : environ 330 envois simultanés,
  chaque message reçu une seule fois. Mesure locale seulement (p95 sous 1 s), ce n’est
  pas la capacité en production.

- **Constructions** (CI) : l’image du serveur se construit, applique les migrations
  et répond ; l’application se construit pour le web.
- **Sessions expirées** : refusées (test ajouté).

Reste pour finir le lot : essais sur de vrais téléphones et avec de vrais testeurs,
serveur hébergé, mesure de charge sur ce serveur, lecteur d’écran essayé à la main.
La revue de sécurité indépendante reste à faire avant toute publication.

## Serveur sur Vercel (28/12/2026) : EN LIGNE, CONNEXION NON CONFIGURÉE

`https://gud-vib-app.vercel.app` (Root Directory `services/api`). Vérifié sur place :
base joignable (`/v1/health/ready`), routes protégées refusées (401), requête mal
formée refusée (400). Restent à faire : identifiants Google (`GOOGLE_CLIENT_IDS`),
adresse du serveur dans l'application, essais sur de vrais téléphones, mesure de charge.

## Canaux (29/12/2026) : CODÉS ET TESTÉS EN LOCAL, serveur en ligne

Publics ou privés par code, publications (texte), vues, réactions, commentaires,
programmation, administrateurs, sourdine, signalement. **Non chiffrés de bout en bout**
(diffusion publique, annoncé dans l’application et la politique de confidentialité).
Migrations 0015 et 0016 appliquées. Jamais essayés sur un téléphone.

## Copie sur le téléphone (30/12/2026, Android)

Messages, photos, vidéos, documents et vocaux gardés, chiffrés (AES-256-GCM, côté
Android), dans un dossier choisi une fois par la personne : il reste après une
désinstallation. Écrite à l'ouverture et quand on quitte l'application. Après
réinstallation, choisir le même dossier ramène tout.

Choix de l'utilisateur : la clé est « automatique ». Le serveur la tire, la garde
scellée (dérivée de `PIN_PEPPER`) et la rend après la connexion (et le code à
4 chiffres s'il y en a un). Écart assumé avec « les clés restent sur le téléphone » :
le serveur a la clé, mais jamais la copie.

Limites : pas de fichier de plus de 150 Mo ; rien des messages éphémères ni des
discussions protégées ; ce qui arrive application fermée est copié à la prochaine
ouverture ; pas encore essayé sur un vrai téléphone (testé avec un dossier simulé).

**30/12/2026** : Google Drive est retiré. La sauvegarde (texte seul, chiffré avec la
clé notée par la personne, 1 Mo au plus, les plus anciens messages laissés au-delà)
est de nouveau sur le serveur GudVib (`/v1/me/backup`, base de données), effacée avec
le compte.

**30/12/2026, fichiers et vocaux** : les vocaux passent par le stockage de fichiers
(R2), comme les autres médias. Discussions : effacés 2 jours après téléchargement par tous
les appareils, 10 jours au plus. La sauvegarde du texte est un objet R2 (3 Mo au plus).
Canaux, groupes publics et statuts gardent leurs durées. Les versions 1.1.2 et
antérieures voient seulement « 🎤 0:12 » pour un vocal envoyé par la 1.1.3.

**30/12/2026, @admin** : troisième compte officiel, qui écrit à une personne à la
fois (Administration > Utilisateurs > Écrire en privé), et de lui-même quand Premium
est offert. Le message n'est servi qu'à son destinataire ; il n'est pas chiffré de
bout en bout (comme les autres comptes officiels) et on ne peut pas y répondre.
Visible à partir de la 1.1.3.

## 31/12/2026

- **Écrire sans attendre.** Un appareil sans groupe utilisable (réinstallation, état perdu) recommence le groupe (`reset` sur `chats/:id/commits`) au lieu d'attendre le prochain message du correspondant.
- **Notifications écrites par le téléphone** (migration 0045) : nom, aperçu, répondre, marquer comme lu, appel en plein écran ; alertes de demande acceptée, réponse, mention et fin de Premium. Pas encore essayées sur un vrai téléphone.
- **Copie sur le téléphone** : dossier Documents/GudVib créé par l'application.
- **Statuts officiels** : « @admin » publie aussi des statuts visibles par tous (`GET channels/official/admin`), avec le logo GudVib.
- **À proximité** : visible à partir de la première recherche, sans limite de durée, jusqu'à l'interrupteur « Me trouver à proximité » (Confidentialité). Ni fenêtre ni bouton sur l'écran.

