# ADR 0007 — Fournisseur des appels audio et vidéo

**Statut : PROPOSÉ — à trancher au Lot 8. Aucun code.**

Demande du propriétaire (26/12/2026) : « Prévoir Mux ou Cloudflare Stream pour appels audio
et vidéo ». La spécification cite WebRTC avec LiveKit « ou solution SFU équivalente ».

## Constats (vérifiés le 26/12/2026)

- **Mux** a arrêté Mux Real-Time Video
  ([annonce](https://www.mux.com/docs/changelog/real-time-video-and-studio-shutdown)).
  Restent le direct et la vidéo à la demande : diffusion, pas d'appels.
- **Cloudflare Stream** est un service de vidéo et de direct. Pour les appels, Cloudflare
  propose **[Realtime](https://developers.cloudflare.com/realtime/)** : TURN, SFU et
  RealtimeKit.
- Stream et Mux ré-encodent les médias, donc doivent pouvoir les lire : incompatible avec
  des appels ou des statuts privés chiffrés de bout en bout.

## Orientation proposée

| Cas | Solution | Chiffrement |
|---|---|---|
| Appel à deux | WebRTC pair à pair + Cloudflare TURN en relais | DTLS-SRTP entre les deux appareils ; TURN ne relaie que des paquets chiffrés |
| Appel de groupe | SFU (Cloudflare Realtime SFU ou LiveKit) | Chiffrement des trames en plus (SFrame ou équivalent) : DTLS s'arrête au SFU |
| Diffusion publique, si un jour | Cloudflare Stream ou Mux | Pas d'E2EE, à annoncer clairement |

Pour l'appel à deux, les empreintes DTLS doivent passer par la signalisation E2EE, sinon le
serveur pourrait s'interposer.

## À vérifier au Lot 8
Plugin Flutter (Android et Web), support du chiffrement de trames par le SFU retenu, coûts,
régions desservies, comportement sur réseau mobile instable.

L'application n'appellera le fournisseur qu'à travers une interface interne, pour pouvoir
en changer. Les jetons du fournisseur seront émis par l'API, jamais embarqués dans l'app.

## Autres options recensées

| Option | Remarque |
|---|---|
| LiveKit | Open source, auto-hébergeable, SDK Flutter, [E2EE documenté](https://docs.livekit.io/transport/encryption/) ; candidat principal pour les groupes |
| Stream Video (getstream.io) | [E2EE Flutter](https://getstream.io/video/docs/flutter/guides/end-to-end-encryption/) limité à Android, iOS, macOS |
| Agora, Daily, 100ms, Vonage, Amazon Chime, Twilio Video | Commerciaux ; E2EE et tarifs non vérifiés |
| mediasoup, Janus, Jitsi | Open source à héberger ; intégration Flutter plus lourde |

## 26/12/2026 — LiveKit retenu

Choix du propriétaire après comparaison des tarifs. Voir
[COMMUNICATION](../architecture/COMMUNICATION.md).
