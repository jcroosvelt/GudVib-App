# Demandes du propriétaire : suivi

Une case n'est cochée que lorsque la fonction marche vraiment et qu'elle est testée.

## Menu et compte
- [x] Menu et Paramètres réunis, tout visible à l'ouverture
- [x] Compte : nom, prénom, nom affiché, pseudo, bio, date de naissance, e-mail, ville, situation, déconnexion
- [x] Compte : retirer « Modifier le profil » (on modifie depuis « Mon profil », sous la photo)
- [x] Photo de profil : « Voir la photo » ou « Changer la photo »
- [x] Compte : changer de compte sans se déconnecter
- [x] Compte : mot de passe (le PIN de l'inscription)
- [x] Compte : récupération du compte (par le compte Google ; aucun e-mail n’est envoyé par GudVib pour l’instant)

## Confidentialité
- [x] Accusés de lecture et indicateur de saisie activés par défaut
- [x] Aperçu des liens (préparé par l'expéditeur, chiffré)
- [ ] Captures d’écran : discussions, profil, statuts (codé ; blocage Android à vérifier sur un téléphone)
- [x] Messages éphémères (durée habituelle pour les discussions à deux)

## Discussions
- [x] Entrée pour envoyer
- [ ] Visibilité des médias (codé ; à vérifier sur un téléphone)
- [x] Historique des discussions (exporter, tout effacer)
- [x] Transférer les discussions (par la sauvegarde chiffrée, restaurée sur le nouveau téléphone)
- [x] Fond d'écran : couleurs, les deux fonds fournis, photo de la galerie, par discussion ou général

## Apparence
- [x] Une dizaine de styles de bulles
- [ ] Icône de l’application, dont des icônes discrètes (codé, Android compile ; à vérifier sur un téléphone)
- [x] Couleur principale de l'application

## Notifications (discussions, groupes ; canaux à faire)
- [ ] Son des messages (codé, 8 sons, aussi application fermée ; à écouter sur un téléphone)
- [ ] Son des appels (codé, 6 sonneries ; à écouter sur un téléphone)
- [x] Rappels (application ouverte)
- [ ] Vibreur (codé ; à vérifier sur un téléphone)

## Stockage
- [x] Sauvegarde des discussions
- [x] Utilisation du réseau (hors appels et navigateur)
- [ ] Proxy (codé ; à essayer avec un vrai proxy)

## Fonctions retrouvées, pas encore faites (inventaire du 29/12/2026)

Faisables sans rien attendre :
- [x] Transférer un message à un autre contact ou groupe
- [x] Page des médias, documents et liens partagés d’une discussion
- [ ] Alertes de nouvelles publications des canaux
- [ ] Autocollants
- [ ] Contrôle parental et contenu 18+ (démo seulement)
- [ ] « Qui peut m’appeler » (démo seulement)
- [ ] Suppression du compte après inactivité (démo seulement)
- [x] En ligne, dernière connexion et point vert (29/12/2026 ; visible après la mise à jour du serveur et un nouvel APK)
- [x] Archiver une discussion
- [ ] Numéro de sécurité d’un contact à comparer (cahier des charges)
- [ ] Synchroniser les contacts du téléphone (démo seulement ; à confirmer, le cahier des charges ne l’exige pas)

En attente du propriétaire :
- [ ] Notifications application fermée : messages et appels à deux (codées, clé Firebase acceptée ; à essayer sur un téléphone, avec une nouvelle APK)
- [ ] Notifications des canaux, des groupes publics, des statuts et des demandes de connexion
- [ ] Photos, vidéos et fichiers en ligne (R2 branché le 29/12 ; à essayer sur un téléphone)
- [ ] Appels à deux et réunions (LiveKit branché le 29/12 ; à essayer sur un téléphone)
- [ ] Directs audio et vidéo, avec demande pour rejoindre (codés, essayés sur le Web ; à essayer sur un téléphone, avec une nouvelle APK)
- [x] Lancer un direct est réservé aux abonnés Premium (les regarder et monter sur scène reste libre)
- [ ] Paiement Premium (Google Play)
- [ ] Sauvegarde Google Drive / iCloud (autorisations Google, application iOS)
- [ ] Essais sur de vrais téléphones, testeurs, revue de sécurité indépendante

Reporté par le propriétaire : « Vibes ».

## Autres
- [x] Broadcast (liste de diffusion, 200 personnes)
- [x] Page Abonnement
- [x] Navigateur intégré
- [x] À propos : « Powered by JC Multimedia Studio » avec lien
- [x] Nouvel appel : on choisit un contact, l'appel part
- [x] Aperçu des statuts dans les cercles ; un seul bouton « + »
- [x] Chiffrement indisponible : cause affichée, « Réessayer » ou « Réparer »
- [x] Inviter une personne : carte avec QR code
- [x] Aide & Support
- [x] Canaux : créer (public ou privé par code), trouver, suivre, publier (signer, programmer, modifier, épingler, supprimer), vues, réactions, commentaires avec réponses, sourdine, administrateurs, signalement
- [ ] Canaux : sondages (photos, vidéos, fichiers et vocaux sont codés et attendent R2)
- [ ] Canaux : publier sans notification, statistiques détaillées

## Recherche et contacts (29/12/2026)

Demandé : trouver quelqu'un par nom complet, pseudo, adresse e-mail ou numéro
(s'il l'a renseigné) ; résultats pendant la frappe, avec aussi les groupes et
les canaux ; fiche contact réunissant pseudo, nom, numéro et e-mail.

Fait. Choix pris : le serveur ne garde qu'une empreinte du numéro et de l'adresse
Google ; la fiche contact reste sur l'appareil ; les groupes, chiffrés, sont
cherchés seulement parmi les siens. Le numéro n'est pas vérifié par SMS.

## Demandes à accepter, groupes et canaux (29/12/2026)

- [x] On communique seulement après une demande acceptée (comme Facebook) ; plus de fiche contact
- [x] Nom choisi : « demande de connexion » (pas « demande d'ami »)
- [x] Canaux ouverts à tous, abonnés illimités ; les noms des administrateurs ne se voient qu'entre eux
- [x] Groupes privés : on n'ajoute que ses contacts
- [x] Groupes publics, non chiffrés : « Rejoindre » est immédiat, 5 000 membres au plus, exclusion par les administrateurs (texte seulement)
- [ ] Groupes privés jusqu'à 5 000 personnes (codé et testé sur le serveur ; à essayer à grande échelle avec de vrais téléphones)
- [x] Sans abonnement : 20 canaux et 20 groupes créés au plus
- [x] Onglet unique : groupes et canaux ensemble, petite icône pour les distinguer
- [x] Envoi de photos, vidéos, documents et vocaux dans tous les groupes et canaux (en ligne dès que Cloudflare R2 sera activé)
- [x] Canaux : les abonnés ne publient pas ; commentaires fermés par défaut, ouverts publication par publication

## Réduire le coût du stockage (29/12/2026)

- [x] Fichier de discussion effacé dès que tous les destinataires l'ont reçu
- [x] Fichiers des canaux et groupes publics : 45 jours sur le serveur, gardés sur les appareils qui les ont affichés
- [x] Fichiers non récupérés : 14 jours
- [x] Vidéos compressées en 720p ou moins (à juger sur un vrai téléphone)
- [x] Pas de limite pour les comptes gratuits


## Démarrage, statuts, recherche, sonneries (29/12/2026)

- [x] Écran d'ouverture : le logo apparaît en entier
- [x] On n'ajoute plus de statut depuis Discussions ni Groupes (on les voit seulement)
- [x] Recherche (bouton du haut et bouton « écrire ») : mes contacts, mes groupes, mes canaux, recherche globale
- [x] Sonneries libres de droits (lomiri-sounds, auteurs cités dans « À propos »)
- [x] Compte : toucher un champ (Prénom…) ouvre directement sa saisie
- [x] Le faux message « La messagerie chiffrée… pas encore disponible » est retiré
- [x] Visibilité des médias activée par défaut
- [x] Sauvegarde : Google Drive seulement, plus de « Serveur GudVib »
- [x] Statuts : « Mes contacts sauf… » et « Seulement… » ouvrent la liste des contacts à cocher
- [x] Menu : « Se déconnecter » devient « Changer de compte » (la déconnexion reste dans « Compte »)
- [x] Recadrer l'image (profil, groupe, discussion, canal, statut)
- [x] Groupes et canaux : photo (en touchant le profil), nom et description modifiables par les admins seulement
- [x] Demande de connexion : arrive dans les discussions comme un message, avec notification
- [x] Toucher le nom d'un contact dans une discussion : ouvrir son profil
- [x] Menu des discussions, groupes et canaux : étroit et compact
- [x] Galerie intégrée : mode album (à essayer sur le téléphone)
- [x] Fond blanc par défaut pour les nouvelles discussions
- [x] Destinataire déconnecté : le message part quand même, tout de suite (en ligne ; à essayer sur le téléphone)
- [x] Envoi d'une photo prise avec l'appareil photo (à essayer sur le téléphone)
- [x] Bulle des publications à la taille du texte
- [x] Aucune réponse ni réaction sur les comptes officiels
- [x] Prix affichés en dollars, taux en gourdes réglé dans l'administration
- [x] Bibliothèque d'émojis complète (familles, récents, teintes, recherche en 4 langues)

## Hors ligne et doublons (29/12/2026)

- [x] L'application s'ouvre sans internet (compte, discussions et listes gardés sur le téléphone)
- [x] Messages écrits sans réseau mis en file d'envoi, puis envoyés dans l'ordre au retour de la connexion, tant que l'application est ouverte
- [x] Envoi et réception quand l'application est complètement fermée (Android ; pas après « Forcer l'arrêt »)
- [x] Une même fonction à un seul endroit : doublons retirés des réglages, du profil, de la sécurité, des appareils, de l'aide et des statuts
- [x] L'application ne déconnecte plus quand la connexion est mauvaise (en ligne ; à essayer sur le téléphone)
- [ ] Icône de notification : la bulle et la vague du logo, en une seule couleur (dans le prochain APK)
- [ ] Heure des messages : celle du téléphone (dans le prochain APK)
- [ ] Émojis récents affichés sur les téléphones plus anciens (dans le prochain APK)
- [ ] Statut repartagé : plus aucune mention « Repartagé de… » (dans le prochain APK)
- [ ] Statut repartagé : une notification avertit son auteur (dans le prochain APK)
- [ ] Comptes officiels et bouton d'administration qui manquaient parfois à la connexion (dans le prochain APK)
- [ ] Tirer une bulle sur le côté pour répondre (dans le prochain APK)
- [ ] La ligne « Vu aujourd'hui à… » défile quand elle est trop longue (dans le prochain APK)
- [ ] Épingler un message dans une discussion (ne faisait rien ; dans le prochain APK)
- [ ] Menu : un bouton « Paramètres » regroupe Compte, Confidentialité et sécurité, Notifications, Discussions, Apparence, Langue, Stockage et Accessibilité (dans le prochain APK)
- [ ] Notifications application fermée : autorisation de rester actif demandée, session gardée vivante en arrière-plan (dans le prochain APK ; à essayer sur le téléphone)
- [ ] Appel entrant qui sonne en plein écran, application fermée (aujourd'hui : une simple notification)
- [ ] « Powered by JC Multimedia Studio » en bas du menu (dans le prochain APK)
- [ ] Suggestions de contacts par le répertoire (l'un a le numéro de l'autre), sur accord (dans le prochain APK)
- [ ] « À proximité » : trouver des personnes proches par la position, sur accord (dans le prochain APK)
- [ ] Partager sa position dans les discussions (dans le prochain APK ; sans aperçu de carte)
- [ ] Photos de profil stables (dans le prochain APK ; à vérifier sur le téléphone)
- [ ] Coches « envoyé, reçu, lu » dans la liste des discussions (dans le prochain APK)

## 30/12/2026, d'après des captures (« Données et stockage » et « Paramètres des échanges »)

- [ ] Données et stockage : utilisation du stockage et des données, emplacement ; téléchargement
      automatique (données mobiles, Wi-Fi, itinérance, types et taille, réinitialiser) ; enregistrer
      dans la galerie (discussions, groupes, canaux) ; lecture pendant le téléchargement ;
      économiser les données des appels ; proxy (codé, dans le prochain APK ; à essayer sur un téléphone)
- [ ] Carte pour le partage de position (codé, dans le prochain APK)
- [x] Paramètres des échanges (le partage direct reste à essayer sur un téléphone, avec la
      prochaine APK ; les autocollants et la transcription par GudVib ne sont pas faits) : taille du texte avec aperçu, fond d'écran, couleur du nom, thèmes
      de couleur, mode nuit, coins des messages, liste sur deux ou trois lignes, icône, geste de
      glissement sur la liste, navigateur intégré (oui/non), animations, autocollants et emojis,
      transcription (dictée), média suivant au toucher du bord, écouter à l'oreille, enregistrer à
      l'oreille, mettre la musique en pause (enregistrement, lecture), choix du micro, partage
      direct, contenu 18+, Entrée pour envoyer, unités de distance
- [ ] Notifications et sons (30/12/2026, d'après des captures) : tous les comptes ou le compte
      courant ; discussions, groupes, canaux, statuts, réactions (avec exceptions) ; appels
      (vibreur, sonnerie) ; compteur (afficher, inclure les discussions en sourdine, compter les
      messages) ; dans l'application (sons, vibrations, aperçu, sons dans la discussion, bannière) ;
      événements (un contact a rejoint, messages épinglés) ; maintenir l'application active,
      connexion en arrière-plan, répéter les notifications ; tout réinitialiser (codé, dans le
      prochain APK ; à essayer sur un téléphone. Pas d'interrupteur « connexion en arrière-plan » :
      GudVib n'en garde pas, c'est Firebase qui réveille le téléphone. La répétition ne marche que
      tant que l'application reste ouverte. Les épingles sont désormais vues par toute la discussion)
- [ ] Notifications (30/12/2026) : aperçu du message et bouton « Répondre » pour répondre sans ouvrir
      l'application (l'aperçu est déchiffré sur le téléphone : le serveur et Google ne voient rien)
- [ ] Profil des canaux et des groupes, d'après des captures (30/12/2026) : grande photo centrée, nom,
      nombre d'abonnés ou de membres ; boutons notifications, offrir, partager, quitter ; description,
      lien et code QR ; onglets Médias et Liens en grille ; menu : partager, envoyer un cadeau, créer
      un raccourci, quitter
- [ ] Profil des contacts, d'après une capture (30/12/2026), « quelques-unes de ces fonctions » : messages
      éphémères (autosuppression), partager le contact, bloquer, renommer, supprimer le contact, offrir
      un cadeau (un abonnement premium), créer un raccourci, signaler ; « échange secret » sans objet
      (toutes les discussions sont déjà chiffrées)
- [ ] Espace de stockage propre pour les médias, visible dans les fichiers du téléphone comme WhatsApp et
      Telegram, avec dossiers et sous-dossiers par catégorie de média (30/12/2026) (codé, dans le prochain
      APK ; à essayer sur un téléphone)
- [ ] Statuts des groupes et des canaux, pour leurs membres et leurs abonnés (30/12/2026)
- [x] Vocabulaire partout : un groupe a des « membres », un canal a des « abonnés » (30/12/2026)
- [ ] Page « Lien du groupe / du canal » dans leur profil, d'après la capture WhatsApp : copier le lien, le transférer dans GudVib, l'envoyer par SMS, le partager, code QR, réinitialiser le lien ; autorisations (approbation d'un admin pour rejoindre, qui voit le lien) (30/12/2026)
- [ ] Tous les liens de l'application ont un aperçu (titre, image, description), dans GudVib comme sur Facebook, WhatsApp et les autres plateformes (30/12/2026)
- [x] Essais avec 50 puis 100 personnes en même temps (30/12/2026), sur une copie du serveur : trois
      pannes trouvées et corrigées (inscriptions refusées derrière une même adresse ; blocage de la
      base quand beaucoup lisent les mêmes publications ; demandes en erreur faute de connexions à
      la base)
- [ ] Contenu pour adultes (30/12/2026) : date de naissance de 18 ans ou plus exigée pour voir ou
      créer un espace 18+, même par un lien ; écran d'avertissement, sans flou sur les photos et
      vidéos (flou retiré à la demande du 30/12/2026) (codé, dans le prochain APK ; l'âge est
      déclaré, pas vérifié)
- [ ] Propriétaire d'un groupe privé ou public anonyme au choix : affiché « Admin », sans photo ni
      pseudo, pour tous les autres, administrateurs compris (30/12/2026) (codé, dans le prochain APK)
- [ ] Choisir les sons de notification parmi les fichiers audio (MP3) du téléphone, avec une liste
      intégrée à l'application (30/12/2026) (codé, dans le prochain APK ; à essayer sur un téléphone)
- [ ] Barre du bas (Discussions, Statuts, Espaces, Appels) : des icônes originales propres à GudVib
      à la place des icônes courantes (30/12/2026)
- [ ] Badge sur l'icône de l'application, qui compte les notifications (30/12/2026) (codé, dans le prochain APK ; à essayer sur un téléphone)
- [ ] Widget Android (30/12/2026) avec les noms des dernières discussions et les raccourcis Message, Statut, Appel (codé, dans le prochain APK ; à essayer sur un téléphone)
