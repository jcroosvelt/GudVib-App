# Fonctions à connecter : architecture proposée

Rédigé le 26/12/2026. **Rien de ce document n’est en service** (sauf mention) ; les
écrans correspondants n’existent qu’en mode démo (`features/preview`, textes en
français seulement). Chiffres et fournisseurs sont des propositions.

## 1. Fichiers : photos, vidéos, documents, vocaux sans limite

Stockage : Cloudflare R2, bucket privé `gudvib-media` (**R2 à activer** par le
propriétaire), relais temporaire : objet effacé quand tous les destinataires l’ont
reçu, 30 jours au plus.

- L’appareil tire une clé par fichier (AES-256-GCM) et le chiffre **par blocs de
  1 Mio**, chaque bloc authentifié avec son numéro et un marqueur de dernier bloc
  (ni troncature ni réordonnancement). Cela permet de lire une vidéo pendant son
  téléchargement, par requêtes `Range`.
- Le message chiffré MLS transporte : identifiant de l’objet, clé, taille,
  empreinte, type, nom, durée, miniature. Le serveur ne voit ni nom ni type.
- API : `POST /v1/media` (taille → URL signée d’envoi en plusieurs parties, courte
  durée), `GET /v1/media/:id` (URL signée, destinataires seulement),
  `POST /v1/media/:id/received`. Table `media_objects` (propriétaire, taille,
  expiration) et `media_recipients` ; purge planifiée.
- Vocaux : **déjà sans limite de durée** (Opus ou AAC mono 16 kbit/s, découpés en
  parties chiffrées de 360 ko dans le transport des messages). R2 n’est pas
  nécessaire pour eux.
- Vidéo : **100 Mo au plus, 250 Mo pour un compte Premium**, en discussion comme en
  statut ; vérifié par le serveur avant de signer l’envoi.
- Galerie : sélecteur de photos du système (pas l’application Fichiers), photos
  recompressées (2560 px, qualité 85), vidéos en H.264/AAC 720p. « Document »
  envoie les octets d’origine.
- Sur l’appareil : fichiers chiffrés dans le stockage de l’application (IndexedDB
  sur le web), ce qui remplace aussi le coffre pour l’historique.
- Médias partagés et favoris : index local construit depuis les messages.

## 2. Position

Position ponctuelle : latitude et longitude dans le message chiffré, envoyées après
confirmation. En direct : messages chiffrés périodiques avec une heure de fin.
Carte : fournisseur à choisir (afficher une carte lui révèle la zone regardée).

## 3. Listes de diffusion

Liste gardée sur l’appareil ; l’envoi est un message privé chiffré à chaque membre,
marqué « diffusion ».

- Compte normal : 200 destinataires au plus, seulement des **contacts mutuels**.
- Premium : sans limite, y compris des personnes qui ne vous ont pas en contact.
- Tous : réglage « recevoir les diffusions » du destinataire, blocage, signalement.
  Côté serveur : quota quotidien de nouvelles conversations, même en Premium, sinon
  l’envoi illimité à des inconnus devient un outil de spam.

## 4. Statuts

24 h (7 jours avec Premium), vidéo de 5 minutes au plus, texte, photo, voix ;
publiés par des personnes et des groupes. Fichier chiffré sur R2 (section 1), clé
distribuée par MLS aux seuls destinataires choisis : « mes contacts », « sauf… »,
« seulement… ». Tables `stories` (existe, expiration 24 h) et `story_views`. La
notion de contact reste à créer (carnet mutuel), aussi nécessaire aux directs.

## 4 ter. Réagir à un statut

J’aime, repartage, réponse en message privé chiffré, et téléchargement **seulement
si l’auteur l’autorise** (désactivé par défaut). Ce réglage retire le bouton ; il ne
peut pas empêcher une capture d’écran, et l’interface le dit. Le repartage élargit
l’audience : à confirmer, qu’il soit lui aussi soumis à l’accord de l’auteur.

## 5 bis. Mode réunion

Fonctions d’un service de réunion (lien ou code, salle d’attente micro/caméra,
grille, main levée, réactions, messages, sous-titres, présentation d’écran,
enregistrement, contrôles de l’organisateur), à l’identité GudVib. Écrans en démo.
Pour de vrai : WebRTC avec un serveur de relais média (SFU), chiffrement de bout en
bout des flux (incompatible avec l’enregistrement et les sous-titres côté serveur :
à faire sur l’appareil), capture d’écran native, coût au volume.

## 4 bis. Premium et badge

Un badge de vérification suit le nom des comptes Premium (démo seulement). Il
atteste un abonnement, **pas une identité** : le texte affiché au toucher doit le
dire, et les noms imitant une personne ou une marque restent signalables. Demande
les abonnements (achats intégrés) et un champ fourni par le serveur.

## 4 quater. Captures d’écran

L’utilisateur autorise ou non les captures de ses discussions, de son profil et de
ses stories (interrupteurs en démo ; **autorisées par défaut**, choix de l’utilisateur). La règle
suit le contenu : le serveur la transmet et l’application de celui qui regarde
l’applique. Android : `FLAG_SECURE` sur les écrans concernés. iOS : détection
seulement. Web : impossible. Ne jamais la présenter comme une garantie.

## 5. Directs audio et vidéo

Cloudflare Realtime (ou LiveKit) : le serveur crée la salle et des jetons courts,
notifie par push les personnes qui ont l’hôte en contact. **Pas de chiffrement de
bout en bout** pour un direct à large audience : l’écran le dit. Coût à l’usage.
Demande aussi les notifications push (FCM, APNs).

## 6. Plusieurs comptes

Un « emplacement » par compte : les clés du coffre (jeton, appareil) sont
préfixées par l’emplacement ; les clés MLS et l’historique le sont déjà par
identité. Changer de compte reconstruit les services sans déconnexion. Choix du
compte Google à chaque ajout. Aucun changement serveur.

## Déjà en service sans ce qui précède

- Verrouillage de l’application et de discussions : code à 4 chiffres, empreinte ou
  visage (Android ; pas sur le web). Seule une empreinte PBKDF2 du code est gardée ;
  il protège l’écran, pas un téléphone compromis ; « code oublié » efface tout.
- Vérification en deux étapes : code à 4 chiffres demandé sur une nouvelle
  installation. Serveur : hachage lent avec secret `PIN_PEPPER`, 5 essais puis
  pause (15 min, 1 h, 24 h). Code oublié : retiré 7 jours après la demande si aucun
  appareil connecté ne s’est manifesté (**choix proposé, à confirmer**).
