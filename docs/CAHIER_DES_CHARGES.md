# Cahier des charges — compléments

Ajouts demandés après le document initial. Ils le complètent ou le remplacent sur
les points cités.

## Onglet « Groupes et canaux » (ajouté le 28/12/2026)

L’onglet « Groupes » réunit les groupes et les canaux sous un seul nom (choisi le
28/12/2026) : **Espaces** en français, **Hub** en anglais, **Espacios** en espagnol,
**Espaços** en portugais. Les quatre onglets : Discussions, Espaces, Statuts, Appels.

## Canaux (ajouté le 28/12/2026)

Demande : réunir les canaux de Telegram et les chaînes de WhatsApp. **Première version codée le 29/12/2026** (reste : voir DEMANDES.md). Fonctions demandées et propositions validées le 28/12/2026.

### Demandé
- Abonnés sans limite.
- Nombre de vues sur chaque publication.
- Réactions.
- Commentaires possibles, comme sur Telegram.

### Propositions validées
| Fonction | Détail |
|---|---|
| Canal public | Lien et identifiant unique `@nom`, visible dans la recherche et un annuaire |
| Canal privé | Accès par lien d’invitation révocable, avec approbation possible |
| Publication | Réservée au propriétaire et aux administrateurs, avec des droits par personne ; signature facultative |
| Contenu | Texte, photos, vidéos, fichiers, vocaux, sondages, liens |
| Gestion des publications | Programmer, modifier, supprimer, épingler, publier sans notification |
| Commentaires | Activés ou non par canal et par publication ; réponses ; modération |
| Réactions | Activées ou non ; choix des émojis permis |
| Partage | Transfert avec mention du canal ; le propriétaire peut l’interdire |
| Abonné | S’abonner, mettre en sourdine, quitter, signaler |
| Vie privée | Les abonnés ne voient pas la liste des abonnés ; une vue compte une fois par compte, sans dire qui a vu |
| Statistiques | Abonnés, vues, réactions, partages (totaux seulement) |
| Historique | Un nouvel abonné lit les publications précédentes |
| Vérification | Badge pour les canaux vérifiés |

### Conséquences à respecter
- **Un canal n’est pas chiffré de bout en bout.** Avec des abonnés sans limite, des
  liens publics et un historique ouvert aux nouveaux venus, le serveur peut lire le
  contenu (comme sur Telegram et WhatsApp). L’application doit le dire à l’écran, et
  la politique de confidentialité doit le préciser avant l’ouverture. Les discussions,
  groupes et statuts privés restent chiffrés de bout en bout.
- **Modération obligatoire** : signalement, blocage, retrait d’un contenu ou d’un
  canal, règles d’utilisation. Les magasins d’applications l’exigent pour du contenu
  public.
- **Architecture** : une publication est enregistrée une seule fois et lue par les
  abonnés (pas une copie par abonné) ; vues et réactions sont des compteurs.

### Ordre
Lot à part, après les lots en cours.

## Vibes (idées retenues pour plus tard, 28/12/2026)

Fonction propre à GudVib, **non codée**, à reprendre quand le propriétaire le demandera.

1. **Vibe du moment** : ambiance (émoji, couleur, mots) en anneau autour de la photo,
   quelques heures, audience choisie ; signal quand deux amis sont « partants ».
2. **Vibe d’une discussion** : fond, couleurs et animation partagés.
3. **Capsule** : message qui s’ouvre à une date choisie.
4. **Vibe commune** : mosaïque d’un groupe sur un thème pendant 24 heures.
5. **Bulle vocale** : salon audio d’un groupe, sans sonnerie.
