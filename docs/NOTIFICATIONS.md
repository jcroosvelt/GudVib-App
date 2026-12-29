# Notifications application fermée (Firebase Cloud Messaging)

## Ce qui part vers Google
- Un titre « GudVib » et l'une de ces phrases : « Nouveau message », « Appel entrant »,
  « Appel manqué », « Un direct a commencé » (dans la langue de l'application).
- L'identifiant technique de la discussion, pour l'ouvrir au toucher.
- Avec une icône discrète (Notes, Calculatrice, Météo), rien n'est envoyé.
- Jamais de nom, de pseudo, ni de contenu.

## Sons
- Les sons choisis dans « Notifications » sont dans les ressources Android (`raw/tone_*`,
  `raw/ring_*`), tirés de lomiri-sounds (CC BY-SA 3.0, CC BY 4.0, CC0).
- Android fige le son d'un canal : l'application crée un canal par son choisi
  (`messages_3`, `calls_2`) et le dit au serveur (`PUT me/device/push/sounds`). Un
  téléphone qui n'a rien dit reste sur `messages` et `calls`.

## Quand
- Messages : seulement ceux à lire (`notify` envoyé par l'application) ; ni les accusés,
  ni les réactions, ni les corrections.
- Appels à deux : à la sonnerie (60 s), puis « Appel manqué » si l'appelant renonce.
- Directs : une fois, à chaque personne annoncée (10 minutes) ; la toucher ouvre les statuts.
- Jamais aux appareils de l'auteur, ni si la discussion est en sourdine, ni si le
  réglage correspondant est coupé, ni après une déconnexion.
- Pas encore : publications des canaux et des groupes publics, statuts, demandes de
  connexion.

## Réglage du serveur
Une seule variable secrète : `FIREBASE_SERVICE_ACCOUNT`, le fichier JSON entier de la clé
d'un compte de service qui n'a **que** le rôle « Administrateur de l'API Firebase Cloud
Messaging ». `GET /v1/health/push` répond `ok` ou dit quoi corriger.

## Application Android
Le téléphone est désigné par son identifiant d'installation Firebase.
`apps/mobile/android/app/google-services.json` (fichier de Firebase, **non versionné**,
partie `com.gudvib.app` seulement). Sans lui, l'application se compile et les
notifications restent éteintes.
