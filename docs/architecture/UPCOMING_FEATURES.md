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
- Vocaux : plus de limite de durée (les 2 minutes actuelles viennent du transport
  dans le message) ; plafond technique de taille par fichier, à fixer (2 Gio).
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
marqué « diffusion ». Aucun besoin d’être dans les contacts. Refus : réglage
« recevoir les diffusions » appliqué par l’appareil du destinataire (un client
modifié pourrait omettre la marque). Contre le spam, côté serveur : 50
destinataires par liste, quota quotidien de nouvelles conversations, signalement et
blocage.

## 4. Statuts

24 h (7 jours avec Premium), vidéo de 5 minutes au plus, texte, photo, voix ;
publiés par des personnes et des groupes. Fichier chiffré sur R2 (section 1), clé
distribuée par MLS aux seuls destinataires choisis : « mes contacts », « sauf… »,
« seulement… ». Tables `stories` (existe, expiration 24 h) et `story_views`. La
notion de contact reste à créer (carnet mutuel), aussi nécessaire aux directs.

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

Verrouillage de l’application et de discussions par code (seule une empreinte
PBKDF2 est gardée ; il protège l’écran, pas un téléphone compromis ; « code
oublié » efface tout). Verrouillage à la mise en arrière-plan ; pas de biométrie.
