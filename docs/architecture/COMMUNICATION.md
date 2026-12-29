# Communication en temps réel (LiveKit)

Cadrage d'après le guide « Architecture LiveKit modulaire » remis par le propriétaire
(26/12/2026) : n'activer que ce dont GudVib a besoin.

## Modules

| Module | Besoin de GudVib | État |
|---|---|---|
| `meetings` (réunions de groupe audio/vidéo) | Oui | Codé, essayé sur le Web |
| `calls` (appels audio et vidéo à deux) | Oui | Codé, essayé sur le Web ; ne sonne que si l’application est ouverte |
| `lives` (directs audio et vidéo, public) | Oui | Codé, essayé sur le Web à deux |
| Enregistrement (Egress) | Non | Non déployé, aucun jeton ne le permet |
| OBS / RTMP (Ingress), diffusion à grande audience | Non | Non déployé |

Un module n'existe que si le serveur l'active (`COMMUNICATION_MODULES`, vide par
défaut). Masquer un bouton dans l'application ne suffit pas.

## Décisions de cadrage

- **Qui** : tout compte connecté ayant le code, sauf blocage avec l'organisateur ou
  exclusion. Le code vaut 24 heures.
- **Organisateur** : celui qui crée la réunion ; lui seul exclut ou termine.
- **Plateformes** : Web essayé ; Android codé, jamais essayé sur un téléphone.
- **Hébergement** : LiveKit Cloud pour démarrer ; un serveur à nous plus tard en
  changeant seulement `LIVEKIT_URL` et les clés.
- **Données** : table `meetings` (code, organisateur, exclus, expiration), purgée.
  Ni historique des participants, ni contenu, ni enregistrement.

## Sécurité

- Les clés LiveKit restent sur le serveur. Jeton de 10 minutes, pour une seule salle
  et un seul appareil ; l'application ne choisit ni la salle ni ses droits.
- Son et image chiffrés de bout en bout (chiffrement de trames de LiveKit, AES-GCM).
  La clé, tirée sur l'appareil, voyage seulement dans l'invitation
  (`code#clé`) : l'API et LiveKit ne reçoivent que le code. Sans prise en charge du
  chiffrement, l'application refuse d'entrer.
- **LiveKit voit** : les adresses IP, les horaires, la taille des flux et le pseudo.

## Limites connues

- L'invitation est la clé : qui la reçoit peut écouter. La clé ne change pas quand
  quelqu'un part ; après une exclusion, c'est le serveur qui refuse le retour.
- Une personne exclue dont l'application serait modifiée pourrait réutiliser son
  dernier jeton tant qu'il est valable (quelques minutes).
- Pas encore : salle d'attente, discussion, main levée, sous-titres dans les vraies
  réunions (présents en démo) ; partage d'écran sur Android (service au premier plan).

## Appels à deux

1. `POST /v1/calls` (discussion directe, sans blocage) crée l'appel et ouvre la salle.
2. L'application tire une clé de 256 bits et l'envoie dans un message chiffré de la
   discussion (MLS). Le serveur ne la voit jamais.
3. L'autre appareil vérifie que l'appel sonne encore, puis répond (`answer`, un seul
   appareil) ou refuse (`decline`). `end` raccroche et ferme la salle.
4. Sans réponse après 45 secondes, l'appelant abandonne ; après 60, l'appel est manqué.
5. L'historique (`GET /v1/calls`) garde qui, quand, type, issue et durée pendant 30 jours.
   Le serveur connaît donc ces informations.

Limites : sans notifications push, un appareil dont l'application est fermée ne sonne
pas ; aucune sonnerie sonore (vibration seulement) ; toute personne pouvant vous écrire
peut vous appeler ; pas d'appel de groupe (voir les réunions). Jamais essayé sur un
téléphone ni sur un vrai réseau.

## Directs

1. `POST /v1/lives` ouvre la salle ; seul l'appareil de l'auteur peut envoyer son et image.
2. L'application tire une clé et l'envoie, avec le titre, dans un message chiffré (MLS)
   à chaque connexion de l'audience des statuts, puis les annonce (`announce`). Seules
   les personnes annoncées obtiennent un jeton (`watch`) ; leur téléphone fermé est prévenu.
3. Commentaires et cœurs passent par le canal de données de la salle, chiffré avec la
   même clé. Rien n'est enregistré.
4. Un spectateur peut demander à monter (avec la caméra ou à la voix). L'auteur accepte
   ou refuse ; `POST /v1/lives/:id/stage` donne ou retire le droit d'envoyer. L'application
   n'allume micro et caméra que si la personne l'a demandé. Trois invités au plus.
5. `ping` toutes les 30 secondes ; sans nouvelles pendant 90 secondes, le direct n'existe
   plus. 6 heures au plus. Un seul direct à la fois par compte.

Le serveur connaît : qui lance, quand, avec ou sans caméra, qui a été prévenu. Il ne
connaît ni le titre, ni le son, ni l'image, ni les commentaires.

Limites : les spectateurs voient le pseudo les uns des autres ; une personne bloquée
pendant qu'elle regarde reste jusqu'à son départ ; la limite de trois invités est tenue
par l'application de l'auteur ; l'application de l'auteur doit rester ouverte. Jamais
essayé sur un téléphone.

## Mise en route

Dans les réglages **secrets** du serveur : `LIVEKIT_URL` (wss),
`LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`. Appels et réunions s'allument seuls quand les
trois sont bien formées (`COMMUNICATION_MODULES` sert à n'en garder qu'un) ;
`GET /v1/health/calls` répond `ok` ou nomme la valeur fautive.

Essai local : `livekit-server --dev` et `LIVEKIT_URL=ws://127.0.0.1:7880`.

`apps/mobile/web/e2ee.worker.dart.js` chiffre les trames dans le navigateur. Il vient
de `livekit_client` 2.16.0 et se recompile à chaque changement de version :

```sh
cd apps/mobile
dart compile js --packages=.dart_tool/package_config.json \
  ~/.pub-cache/hosted/pub.dev/livekit_client-2.16.0/web/e2ee.worker.dart \
  -o web/e2ee.worker.dart.js -m && rm web/e2ee.worker.dart.js.{deps,map}
```
