# Administration

Un bouton « Administration » apparaît dans le menu du seul compte administrateur. Pour les autres, les routes `/v1/admin/*` répondent comme si elles n'existaient pas.

## Désigner un administrateur

Le rôle est dans la base (`users.is_admin`), vérifié à chaque requête. Pour qu'un compte le reçoive à sa prochaine connexion, ajouter dans `platform_admins` l'empreinte SHA-256 de son adresse en minuscules ; aucune adresse n'est enregistrée ni écrite dans le code. Retirer le rôle : remettre `users.is_admin` à `false` et supprimer l'empreinte.

## Ce qu'on peut faire

| Rubrique | Actions |
|---|---|
| Accueil | chiffres du jour, inscriptions sur 14 jours |
| Comptes | chercher, offrir ou retirer Premium, déconnecter les appareils, suspendre, rétablir |
| Signalements | ignorer, retirer la publication publique, suspendre |
| Canaux et groupes | vérifier, suspendre, rétablir |
| Premium | prix des abonnements, codes cadeaux, derniers paiements |
| Équipe GudVib | écrire à tous comme dans une discussion, publier des statuts (1, 3 ou 7 jours) |
| Annonces | la même chose pour les publicités, sans notification |
| Bandeau d'information | bandeau en haut des discussions pour 1, 3 ou 7 jours, retirer |
| Réglages et services | ouvrir ou fermer inscriptions, directs, réunions, paiements ; état des services |
| Journal | chaque décision, avec sa date, gardée un an |

## Comptes officiels

« Équipe GudVib » et « Annonces » sont deux canaux que tout le monde suit, affichés parmi les discussions. Seuls les administrateurs y publient ; les autres peuvent seulement les mettre en sourdine. Leurs messages et statuts ne sont pas chiffrés de bout en bout.

## Limites

L'administration ne lit aucun contenu chiffré : le serveur ne le peut pas. Les écrans d'administration sont en français.

## Nouvelle version de l'application

Administration → Versions de l'application : « Choisir un fichier » (l'APK signé),
les nouveautés si vous voulez, puis « Publier la version ». Le fichier est envoyé au
stockage, le serveur vérifie son empreinte SHA-256, garde cette seule version et
publie le message de l'Équipe GudVib avec le bouton « Mettre à jour ». C'est
immédiat.

Le lien de téléchargement est celui du site :
`https://gudvib-app.vercel.app/telecharger`. Tant qu'aucune version n'a été
envoyée de cette façon, il donne la copie `apk/beta/GudVib.apk` servie par le site.

Sur les téléphones, Android demande une seule fois d'autoriser GudVib à installer ;
à partir d'Android 12 les mises à jour suivantes passent sans question, puis une
notification permet de rouvrir l'application.

Ne pas publier l'application sur Google Play avec ce mécanisme : Google l'interdit.
