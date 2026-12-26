# Communication en temps réel (LiveKit)

Cadrage d'après le guide « Architecture LiveKit modulaire » remis par le propriétaire
(26/12/2026) : n'activer que ce dont GudVib a besoin.

## Modules

| Module | Besoin de GudVib | État |
|---|---|---|
| `meetings` (réunions de groupe audio/vidéo) | Oui | Codé, essayé sur le Web |
| Appels audio et vidéo à deux (sonnerie) | Oui | Pas commencé : attend les notifications push |
| Direct interactif (présentateurs, public) | Demandé | Pas commencé |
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

## Mise en route

Dans les réglages **secrets** du serveur : `COMMUNICATION_MODULES=meetings`,
`LIVEKIT_URL` (wss), `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`.

Essai local : `livekit-server --dev` et `LIVEKIT_URL=ws://127.0.0.1:7880`.

`apps/mobile/web/e2ee.worker.dart.js` chiffre les trames dans le navigateur. Il vient
de `livekit_client` 2.16.0 et se recompile à chaque changement de version :

```sh
cd apps/mobile
dart compile js --packages=.dart_tool/package_config.json \
  ~/.pub-cache/hosted/pub.dev/livekit_client-2.16.0/web/e2ee.worker.dart \
  -o web/e2ee.worker.dart.js -m && rm web/e2ee.worker.dart.js.{deps,map}
```
