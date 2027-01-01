// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tabChats => 'Discussions';

  @override
  String get tabGroups => 'Groupes';

  @override
  String get tabStories => 'Statuts';

  @override
  String get tabCalls => 'Appels';

  @override
  String get chatsEmptyTitle => 'Aucune discussion';

  @override
  String get chatsEmptyBody =>
      'Touchez le crayon pour écrire à quelqu’un. Vos messages sont chiffrés de bout en bout.';

  @override
  String get groupsEmptyTitle => 'Aucun groupe';

  @override
  String get groupsEmptyBody =>
      'Créez un groupe avec le bouton en bas. Ses messages sont chiffrés de bout en bout.';

  @override
  String get storiesEmptyTitle => 'Aucun statut';

  @override
  String get storiesEmptyBody =>
      'Les statuts de vos contacts et de vos groupes apparaîtront ici pendant 24 heures.';

  @override
  String get callsEmptyTitle => 'Aucun appel';

  @override
  String get callsEmptyBody =>
      'Les appels audio et vidéo ne sont pas encore disponibles dans cette version.';

  @override
  String get menuOpen => 'Ouvrir le menu';

  @override
  String get menuProfile => 'Mon profil';

  @override
  String get menuSettings => 'Paramètres';

  @override
  String get menuPrivacy => 'Confidentialité';

  @override
  String get menuSecurity => 'Sécurité';

  @override
  String get menuDevices => 'Appareils connectés';

  @override
  String get menuNotifications => 'Notifications';

  @override
  String get menuStorage => 'Stockage';

  @override
  String get menuHelp => 'Aide & Support';

  @override
  String get menuReport => 'Signalement';

  @override
  String get menuAbout => 'À propos de GudVib';

  @override
  String get menuSignOut => 'Se déconnecter';

  @override
  String get comingSoon => 'Bientôt disponible';

  @override
  String get tagline => 'Bonnes vibes, bonnes discussions.';

  @override
  String get aboutVersion => 'Version de l\'application';

  @override
  String get aboutServer => 'État du service';

  @override
  String get serverChecking => 'Vérification en cours…';

  @override
  String get serverOk => 'Connecté. Votre version est à jour.';

  @override
  String get serverUpdateAvailable =>
      'Connecté. Une mise à jour est disponible.';

  @override
  String get serverUpdateRequired =>
      'Mise à jour obligatoire : cette version n\'est plus prise en charge.';

  @override
  String get serverNotConfigured =>
      'Cette version de GudVib ne peut pas se connecter.';

  @override
  String get serverOffline =>
      'Impossible de se connecter. Vérifiez votre connexion Internet.';

  @override
  String get serverError => 'Une erreur est survenue. Réessayez.';

  @override
  String get retry => 'Réessayer';

  @override
  String get licenses => 'Licences open source';

  @override
  String get notFoundTitle => 'Page introuvable';

  @override
  String get backHome => 'Retour à l\'accueil';

  @override
  String get demoBanner => 'Mode démo : contenu fictif, rien n’est envoyé';

  @override
  String get myStatus => 'Mon statut';

  @override
  String get searchChats => 'Rechercher une discussion…';

  @override
  String get online => 'En ligne';

  @override
  String get videoCall => 'Appel vidéo';

  @override
  String get audioCall => 'Appel vocal';

  @override
  String get writeMessage => 'Écrire un message…';

  @override
  String get attach => 'Joindre un fichier';

  @override
  String get send => 'Envoyer';

  @override
  String get createGroup => 'Créer un groupe';

  @override
  String get createGroupHint => 'Rassemblez vos proches';

  @override
  String get yourGroups => 'Vos groupes';

  @override
  String get stayConnected => 'Restez connecté';

  @override
  String get stayConnectedBody =>
      'Appelez vos amis et votre famille gratuitement';

  @override
  String get newCall => 'Nouvel appel';

  @override
  String get recentCalls => 'Appels récents';

  @override
  String get followers => 'Abonnés';

  @override
  String get following => 'Abonnements';

  @override
  String get friends => 'Amis';

  @override
  String get editProfile => 'Modifier le profil';

  @override
  String get memberSince => 'Membre depuis le 1 janv. 2026';

  @override
  String get account => 'Compte';

  @override
  String get appearance => 'Apparence';

  @override
  String get language => 'Langue';

  @override
  String get manageProfile => 'Gérer vos informations';

  @override
  String get premium => 'GudVib Premium';

  @override
  String get premiumHint => 'Plus de possibilités';

  @override
  String memberCount(int count) {
    return '$count membres';
  }

  @override
  String get continueWithGoogle => 'Continuer avec Google';

  @override
  String get noPhoneNumber => 'Aucun numéro de téléphone demandé.';

  @override
  String get signInNotConfigured =>
      'La connexion n’est pas disponible pour le moment.';

  @override
  String get signInFailed => 'La connexion a échoué. Réessayez.';

  @override
  String get usernameTitle => 'Choisissez un pseudo';

  @override
  String get usernameIntro =>
      'Les autres vous trouveront avec ce pseudo, sans numéro de téléphone.';

  @override
  String get usernameLabel => 'Pseudo';

  @override
  String get displayNameLabel => 'Nom affiché';

  @override
  String get usernameRules =>
      '3 à 30 caractères : lettres sans accent, chiffres, « _ » et « . ». Commence par une lettre.';

  @override
  String get usernameAvailable => 'Ce pseudo est disponible.';

  @override
  String get usernameTaken => 'Ce pseudo est déjà pris.';

  @override
  String get usernameReserved => 'Ce pseudo est réservé.';

  @override
  String get usernameInvalid =>
      'Pseudo non valide : 3 à 30 lettres sans accent, chiffres, « _ » ou « . », en commençant par une lettre.';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get newMessage => 'Nouveau message';

  @override
  String get searchPeople => 'Nom, pseudo, e-mail ou numéro';

  @override
  String get newGroup => 'Nouveau groupe';

  @override
  String get addContact => 'Ajouter par pseudo';

  @override
  String get yourContacts => 'Vos contacts';

  @override
  String get nobodyFound => 'Aucun contact trouvé.';

  @override
  String get search => 'Rechercher';

  @override
  String get camera => 'Appareil photo';

  @override
  String get emoji => 'Émoticônes';

  @override
  String get seeAll => 'Tout voir';

  @override
  String get media => 'Médias';

  @override
  String get about => 'À propos';

  @override
  String get noMedia => 'Aucun média';

  @override
  String get changePhoto => 'Changer la photo';

  @override
  String get more => 'Plus d’options';

  @override
  String get pinned => 'Épinglé';

  @override
  String get errorTooSoon => 'Trop tôt : réessayez plus tard.';

  @override
  String get usernameChangeRule =>
      'Vous pouvez changer de pseudo une fois tous les 30 jours.';

  @override
  String get bio => 'Biographie';

  @override
  String get save => 'Enregistrer';

  @override
  String get saved => 'Enregistré';

  @override
  String get privacyDiscoverable => 'Qui peut me trouver';

  @override
  String get privacyInvitable => 'Qui peut m’inviter';

  @override
  String get privacyAvatar => 'Qui voit ma photo';

  @override
  String get privacyBio => 'Qui voit ma biographie';

  @override
  String get privacyPresence => 'Qui voit ma présence';

  @override
  String get privacyStories => 'Qui voit mes statuts';

  @override
  String get privacyReadReceipts => 'Accusés de lecture';

  @override
  String get privacyTyping => 'Indicateur de saisie';

  @override
  String get audienceEveryone => 'Tout le monde';

  @override
  String get audienceContacts => 'Contacts';

  @override
  String get audienceNobody => 'Personne';

  @override
  String get blockedAccounts => 'Comptes bloqués';

  @override
  String get noBlocked => 'Aucun compte bloqué';

  @override
  String get block => 'Bloquer';

  @override
  String get unblock => 'Débloquer';

  @override
  String get searchMinimum => 'Au moins 3 caractères';

  @override
  String blockedDone(String username) {
    return '@$username est bloqué';
  }

  @override
  String get displayNameRequired => 'Indiquez un nom.';

  @override
  String get cancel => 'Annuler';

  @override
  String get disconnect => 'Déconnecter';

  @override
  String get disconnectQuestion =>
      'Déconnecter cet appareil ? Il devra se reconnecter.';

  @override
  String get disconnectOthers => 'Déconnecter les autres appareils';

  @override
  String get disconnectOthersQuestion =>
      'Déconnecter tous les autres appareils ?';

  @override
  String get thisDevice => 'Cet appareil';

  @override
  String get recentActivity => 'Activité récente';

  @override
  String get eventSignedIn => 'Connexion au compte';

  @override
  String get eventReused => 'Session fermée par sécurité';

  @override
  String get eventDeviceAdded => 'Nouvel appareil ajouté';

  @override
  String get eventDeviceRevoked => 'Appareil déconnecté';

  @override
  String lastActive(String date) {
    return 'Dernière activité : $date';
  }

  @override
  String get write => 'Écrire';

  @override
  String get close => 'Fermer';

  @override
  String get peerNotReady =>
      'Cette personne ne peut pas encore recevoir de messages.';

  @override
  String get messageNotSent => 'Message non envoyé. Réessayez.';

  @override
  String get safetyNumber => 'Numéro de sécurité';

  @override
  String get safetyNumberHelp =>
      'Comparez ces chiffres avec ceux de votre correspondant, de vive voix. S’ils sont identiques, personne ne s’est interposé entre vous.';

  @override
  String get safetyNumberLater =>
      'Il sera disponible après le premier message.';

  @override
  String get encryptionUnavailable =>
      'L’envoi de messages n’est pas disponible sur cet appareil.';

  @override
  String encryptionNotice(String name) {
    return 'Seuls vous et $name pouvez lire ces messages. Même GudVib ne le peut pas.';
  }

  @override
  String get learnMore => 'En savoir plus';

  @override
  String get encryptionTitle => 'Chiffrement de bout en bout';

  @override
  String get encryptionWhatTitle => 'Qu’est-ce que cela veut dire ?';

  @override
  String encryptionWhat(String name) {
    return 'Seuls vous et $name pouvez lire vos messages.';
  }

  @override
  String get encryptionServerTitle => 'Et GudVib ?';

  @override
  String get encryptionServer =>
      'GudVib ne peut pas les lire, mais sait qui écrit à qui, et quand.';

  @override
  String get encryptionCheckTitle => 'Vérifier';

  @override
  String get encryptionCheck =>
      'Comparez le numéro de sécurité (touchez le nom en haut) avec votre correspondant : s’il est identique, personne ne s’est glissé entre vous.';

  @override
  String get encryptionLimitsTitle => 'Ce que cela ne protège pas';

  @override
  String encryptionLimits(String name) {
    return '$name peut copier ou partager vos messages. Toute personne qui ouvre votre téléphone peut les lire. La version web protège moins bien que l’application.';
  }

  @override
  String get timerOff => 'Désactivés';

  @override
  String get timerDay => '24 heures';

  @override
  String get timerWeek => '7 jours';

  @override
  String get timerQuarter => '90 jours';

  @override
  String get me => 'Moi';

  @override
  String get copy => 'Copier';

  @override
  String get copied => 'Copié';

  @override
  String get exportChat => 'Exporter la discussion';

  @override
  String get exportWarning =>
      'La discussion sera copiée en texte non chiffré. Toute application qui lit le presse-papiers pourra la voir.';

  @override
  String get reply => 'Répondre';

  @override
  String get addFavorite => 'Ajouter aux favoris';

  @override
  String get removeFavorite => 'Retirer des favoris';

  @override
  String get pin => 'Code à 4 chiffres';

  @override
  String get unpin => 'Désépingler';

  @override
  String get deleteForMe => 'Supprimer pour moi';

  @override
  String blockQuestion(String username) {
    return 'Bloquer @$username ? Plus aucun message ne passera entre vous.';
  }

  @override
  String get disappearing => 'Messages éphémères';

  @override
  String get chatTheme => 'Thème de la discussion';

  @override
  String get color => 'Couleur';

  @override
  String get pinChat => 'Épingler la discussion';

  @override
  String get unpinChat => 'Désépingler la discussion';

  @override
  String get clearChat => 'Effacer la discussion';

  @override
  String get clearChatQuestion =>
      'Effacer tous les messages sur cet appareil ? Votre correspondant garde les siens.';

  @override
  String get messageUnavailable => 'Message indisponible';

  @override
  String get favorites => 'Favoris';

  @override
  String get noFavorites => 'Aucun favori';

  @override
  String get noFavoritesBody =>
      'Appuyez longuement sur une discussion ou un message pour l’ajouter.';

  @override
  String get storageHint => 'Messages conservés sur cet appareil.';

  @override
  String get systemLanguage => 'Langue du système';

  @override
  String get voiceMessage => 'Message vocal';

  @override
  String get recording => 'Enregistrement';

  @override
  String get microphoneRefused =>
      'Micro indisponible : autorisez-le pour enregistrer.';

  @override
  String get play => 'Écouter';

  @override
  String get pause => 'Pause';

  @override
  String get appLock => 'Verrouillage de l’application';

  @override
  String get pinAgain => 'Encore une fois';

  @override
  String get choosePin => 'Choisir un code';

  @override
  String get pinTooShort => 'Il faut 4 chiffres.';

  @override
  String get pinDifferent => 'Les deux codes diffèrent.';

  @override
  String get pinWrong => 'Code incorrect.';

  @override
  String get pinWait => 'Trop d’essais : attendez 30 secondes.';

  @override
  String get unlock => 'Déverrouiller';

  @override
  String get changePin => 'Changer le code';

  @override
  String get removeLock => 'Retirer le verrouillage';

  @override
  String get forgotPin => 'Code oublié ?';

  @override
  String get biometricFailed =>
      'L’empreinte n’a pas ouvert l’application. Entrez le code, ou touchez « Code oublié ? ».';

  @override
  String get forgotPinProve =>
      'Déverrouillez votre téléphone pour choisir un nouveau code';

  @override
  String get forgotPinNoScreenLock =>
      'Pour choisir un nouveau code sans rien perdre, activez d’abord le verrouillage d’écran de votre téléphone (code ou schéma), puis revenez ici.';

  @override
  String get lockChat => 'Verrouiller la discussion';

  @override
  String get unlockChat => 'Retirer le verrou';

  @override
  String get lockedChat => 'Discussion verrouillée';

  @override
  String get biometric => 'Empreinte ou Face ID';

  @override
  String get twoFactor => 'Vérification en deux étapes';

  @override
  String get twoFactorWhy =>
      'Ce code vous sera demandé si vous changez de téléphone ou réinstallez l’application.';

  @override
  String get twoFactorEnter =>
      'Saisissez le code de vérification de votre compte.';

  @override
  String get pinLockedServer => 'Trop d’essais. Réessayez plus tard.';

  @override
  String get pinResetPending =>
      'Code oublié : il sera retiré 7 jours après votre demande, si aucun de vos appareils ne se connecte d’ici là. Revenez alors.';

  @override
  String get currentPin => 'Code actuel';

  @override
  String get newPin => 'Nouveau code';

  @override
  String get privacySecurity => 'Confidentialité et sécurité';

  @override
  String get dataStorage => 'Données et stockage';

  @override
  String get accessibility => 'Accessibilité';

  @override
  String get invite => 'Inviter une personne';

  @override
  String inviteText(String name) {
    return 'Rejoins-moi sur GudVib : mon pseudo est @$name.';
  }

  @override
  String get nightMode => 'Mode de nuit';

  @override
  String get modeSystem => 'Comme le téléphone';

  @override
  String get modeLight => 'Jamais';

  @override
  String get modeDark => 'Toujours';

  @override
  String get messageSize => 'Taille du texte des messages';

  @override
  String get messageSample => 'Voici la taille de vos messages.';

  @override
  String get messageColor => 'Couleur du texte des messages reçus';

  @override
  String get enterSends => 'La touche Entrée envoie';

  @override
  String get boldText => 'Texte en gras';

  @override
  String get reduceMotion => 'Réduire les animations';

  @override
  String get privacyHint => 'Photo, bio, présence, groupes, comptes bloqués';

  @override
  String get editMessage => 'Modifier';

  @override
  String get deleteForAll => 'Supprimer pour tout le monde';

  @override
  String get messageDeleted => 'Message supprimé';

  @override
  String get edited => 'modifié';

  @override
  String get editing => 'Modification du message';

  @override
  String get pinMessage => 'Épingler';

  @override
  String get typingNow => 'en train d’écrire…';

  @override
  String get groupName => 'Nom du groupe';

  @override
  String get groupInfo => 'Infos du groupe';

  @override
  String get renameGroup => 'Renommer le groupe';

  @override
  String get addMember => 'Ajouter un membre';

  @override
  String get removeMember => 'Retirer du groupe';

  @override
  String removeMemberQuestion(String name) {
    return 'Retirer $name du groupe ?';
  }

  @override
  String get makeAdmin => 'Nommer administrateur';

  @override
  String get removeAdmin => 'Retirer le rôle d’administrateur';

  @override
  String get roleOwner => 'Propriétaire';

  @override
  String get roleAdmin => 'Administrateur';

  @override
  String get leaveGroup => 'Quitter le groupe';

  @override
  String get leaveGroupQuestion =>
      'Vous ne recevrez plus les messages de ce groupe.';

  @override
  String get notAMember => 'Vous ne faites plus partie de ce groupe.';

  @override
  String groupInvitationFrom(String name) {
    return '$name vous invite dans un groupe';
  }

  @override
  String get acceptInvitation => 'Accepter';

  @override
  String get declineInvitation => 'Refuser';

  @override
  String get invitationPending => 'Invitation envoyée';

  @override
  String get cancelInvitation => 'Annuler l’invitation';

  @override
  String get groupEncryptionNotice =>
      'Seuls les membres de ce groupe peuvent lire ces messages. Même GudVib ne le peut pas.';

  @override
  String get groupEncryptionWhat =>
      'Chaque message est verrouillé sur votre appareil avant de partir. Seuls les appareils des membres du groupe peuvent le déverrouiller.';

  @override
  String get groupEncryptionLimits =>
      'Les membres du groupe peuvent copier ou partager vos messages. Toute personne qui ouvre votre téléphone peut les lire. La version web protège moins bien que l’application.';

  @override
  String get addMembers => 'Ajouter des membres';

  @override
  String get nameTheGroup => 'Donner un nom au groupe';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes choisies',
      one: '1 personne choisie',
    );
    return '$_temp0';
  }

  @override
  String get searchResults => 'Autres résultats';

  @override
  String get searchUsername => 'Rechercher un pseudo';

  @override
  String get next => 'Suivant';

  @override
  String get groupEncrypted => 'Messages chiffrés de bout en bout';

  @override
  String get quickAdd => 'Ajouter';

  @override
  String get quickPin => 'Épingler';

  @override
  String get quickUnpin => 'Désépingler';

  @override
  String get quickFavorite => 'Favori';

  @override
  String get quickLock => 'Verrouiller';

  @override
  String get quickUnlock => 'Ouvrir';

  @override
  String get members => 'Membres';

  @override
  String get groupPhoto => 'Photo du groupe';

  @override
  String get choosePhoto => 'Choisir une photo';

  @override
  String get removePhoto => 'Retirer la photo';

  @override
  String get photoUnreadable => 'Cette photo ne peut pas être lue.';

  @override
  String get membersCan => 'Les membres peuvent';

  @override
  String get settingSend => 'Envoyer des messages';

  @override
  String get settingAdd => 'Ajouter des membres';

  @override
  String get adminsOnly =>
      'Seuls les administrateurs peuvent écrire dans ce groupe.';

  @override
  String get whoAddsMe => 'Qui peut m’ajouter à un groupe';

  @override
  String get addedDirectly => 'On vous ajoute directement.';

  @override
  String get addedByInvitation =>
      'Vous recevez une invitation à accepter ou refuser.';

  @override
  String get addedNever => 'Ni ajout ni invitation.';

  @override
  String get groupReadReceipts => 'Accusés de lecture dans les groupes';

  @override
  String get groupTyping => 'Indicateur de saisie dans les groupes';

  @override
  String get needsGeneralSetting =>
      'Activez d’abord le réglage général ci-dessus.';

  @override
  String get keepVoices => 'Conserver les messages vocaux';

  @override
  String get keepVoicesHint =>
      'Passé ce délai, le son est effacé de cet appareil. Les favoris sont gardés.';

  @override
  String get keepAlways => 'Toujours';

  @override
  String keepDays(int days) {
    return '$days jours';
  }

  @override
  String get removeVoices => 'Supprimer les messages vocaux';

  @override
  String get removeVoicesHint => 'Le texte et les favoris sont gardés.';

  @override
  String get voiceNotes => 'Vocaux';

  @override
  String get textMessages => 'Messages';

  @override
  String seenBy(int count) {
    return 'Vu par $count';
  }

  @override
  String get seenByHint =>
      'Les vues comptent quand les accusés de lecture sont activés.';

  @override
  String get like => 'J’aime';

  @override
  String get unlike => 'Je n’aime plus';

  @override
  String get repost => 'Repartager';

  @override
  String get download => 'Télécharger';

  @override
  String get deleteStatus => 'Supprimer ce statut';

  @override
  String get justNow => 'à l’instant';

  @override
  String minutesAgo(int count) {
    return 'il y a $count min';
  }

  @override
  String hoursAgo(int count) {
    return 'il y a $count h';
  }

  @override
  String get you => 'Vous';

  @override
  String get replySent => 'Réponse envoyée en message privé';

  @override
  String statusSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Statut envoyé à $count contacts',
      one: 'Statut envoyé à 1 contact',
    );
    return '$_temp0';
  }

  @override
  String get statusDeleted => 'Statut supprimé';

  @override
  String get statusInGroup => 'Statut publié dans le groupe';

  @override
  String get newStatus => 'Nouveau statut';

  @override
  String statusIn(String name) {
    return 'Statut dans $name';
  }

  @override
  String get statusLasts => 'Disparaît après 24 h';

  @override
  String get audienceOnlyMe => 'Personne d’autre que vous ne le verra.';

  @override
  String audienceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pour $count contacts',
      one: 'Pour 1 contact',
      zero: 'Aucun contact ne le recevra pour l’instant.',
    );
    return '$_temp0';
  }

  @override
  String get textStatus => 'Statut texte';

  @override
  String get voiceStatus => 'Statut vocal';

  @override
  String get voiceStatusLimit => 'Une minute au plus';

  @override
  String get stopRecording => 'Arrêter l’enregistrement';

  @override
  String get publish => 'Publier';

  @override
  String get muteStatuses => 'Masquer ses statuts';

  @override
  String get unmuteStatuses => 'Réafficher';

  @override
  String get recentStatuses => 'Statuts récents';

  @override
  String get seenStatuses => 'Déjà vus';

  @override
  String get mutedStatuses => 'Statuts masqués';

  @override
  String statusCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count statuts',
      one: '1 statut',
    );
    return '$_temp0';
  }

  @override
  String get statusPrivacy => 'Qui voit mes statuts';

  @override
  String get myContacts => 'Mes contacts';

  @override
  String get contactsExcept => 'Mes contacts sauf…';

  @override
  String get onlyThese => 'Seulement…';

  @override
  String get statusAudienceHint =>
      'Un contact reçoit vos statuts dès que vous lui avez écrit. Le choix vaut pour les prochains statuts, sur cet appareil.';

  @override
  String get noContactsYet => 'Écrivez d’abord à quelqu’un.';

  @override
  String get noMuted => 'Aucun statut masqué.';

  @override
  String get seeStatus => 'Voir le statut';

  @override
  String get statusReplyLabel => 'Statut';

  @override
  String get quickStatus => 'Statut';

  @override
  String get premiumGradient => 'le dégradé';

  @override
  String get premiumFont => 'la police';

  @override
  String get premiumMotion => 'l’animation';

  @override
  String premiumOnly(String items) {
    return 'Réservé au Premium : $items. Choisissez un élément gratuit ou passez au Premium.';
  }

  @override
  String get understood => 'Compris';

  @override
  String get yourText => 'Votre texte';

  @override
  String get writeStatus => 'Écrivez votre statut…';

  @override
  String get tabBackground => 'Fond';

  @override
  String get tabFont => 'Police';

  @override
  String get tabEffect => 'Effet';

  @override
  String get tabMotion => 'Animé';

  @override
  String colorNumber(int count) {
    return 'Couleur $count';
  }

  @override
  String gradientNumber(int count) {
    return 'Dégradé $count';
  }

  @override
  String get mediaPhoto => 'Photo';

  @override
  String get mediaVideo => 'Vidéo';

  @override
  String get mediaCamera => 'Appareil photo';

  @override
  String get mediaCamcorder => 'Filmer';

  @override
  String get addCaption => 'Ajouter une légende…';

  @override
  String get allowDownload => 'Autoriser le téléchargement';

  @override
  String get photoOrVideoStatus => 'Photo ou vidéo';

  @override
  String get mediaTooLarge => 'Fichier trop volumineux (100 Mo au plus).';

  @override
  String get videoTooLong => 'Une vidéo de statut dure 5 minutes au plus.';

  @override
  String get mediaUnsupported => 'Ce fichier ne peut pas être lu.';

  @override
  String get mediaGone => 'Ce fichier n’est plus disponible.';

  @override
  String get mediaOff =>
      'Les photos et vidéos ne sont pas disponibles pour le moment.';

  @override
  String get mediaSaved => 'Enregistré';

  @override
  String get mediaNotSaved => 'Enregistrement impossible.';

  @override
  String get mediaFiles => 'Photos et vidéos';

  @override
  String get removeMedia => 'Supprimer les photos et vidéos';

  @override
  String get removeMediaHint =>
      'Les favoris restent. Un fichier supprimé ne peut en général plus être retéléchargé.';

  @override
  String get incomingAudio => 'Appel vocal entrant…';

  @override
  String get incomingVideo => 'Appel vidéo entrant…';

  @override
  String get answerCall => 'Répondre';

  @override
  String get declineCall => 'Refuser';

  @override
  String get hangUp => 'Raccrocher';

  @override
  String get muteMic => 'Couper le micro';

  @override
  String get unmuteMic => 'Activer le micro';

  @override
  String get cameraOn => 'Activer la caméra';

  @override
  String get cameraOff => 'Couper la caméra';

  @override
  String get speaker => 'Haut-parleur';

  @override
  String get switchCamera => 'Changer de caméra';

  @override
  String get callRinging => 'Sonnerie…';

  @override
  String get callConnecting => 'Connexion…';

  @override
  String get callEncrypted => 'Chiffré de bout en bout';

  @override
  String get callDeclined => 'Appel refusé';

  @override
  String get noAnswer => 'Pas de réponse';

  @override
  String get callEnded => 'Cet appel est terminé';

  @override
  String get callFailed => 'L’appel n’a pas pu démarrer';

  @override
  String get callsOff => 'Les appels ne sont pas disponibles pour le moment';

  @override
  String get callNotEncryptable =>
      'Les appels ne sont pas disponibles sur cet appareil';

  @override
  String get callNoMedia => 'Micro ou caméra non autorisé';

  @override
  String get callOtherKey => 'Appel illisible : raccrochez';

  @override
  String get missedCall => 'Manqué';

  @override
  String get declinedCall => 'Refusé';

  @override
  String get outgoingCall => 'Sortant';

  @override
  String get incomingCall => 'Entrant';

  @override
  String get noCallsYet =>
      'Vos appels apparaîtront ici. Pour appeler quelqu’un, ouvrez sa discussion ou touchez « Nouvel appel ».';

  @override
  String get noOneToCall =>
      'Écrivez d’abord à quelqu’un : vous pourrez ensuite l’appeler.';

  @override
  String get meetingMode => 'Mode réunion';

  @override
  String get gallerySeveral => 'Choisir plusieurs';

  @override
  String get gallery => 'Galerie';

  @override
  String get galleryRefused => 'GudVib n’a pas accès à vos photos et vidéos.';

  @override
  String get galleryEmpty => 'Aucune photo ni vidéo';

  @override
  String get openSettings => 'Ouvrir les réglages';

  @override
  String get mediaDocument => 'Fichier';

  @override
  String get sendFile => 'Envoyer le fichier ?';

  @override
  String get originalWarning =>
      'Envoyé tel quel, avec ce que l’appareil y a inscrit (lieu, date).';

  @override
  String get fileSaved => 'Fichier enregistré';

  @override
  String get preparingVideo => 'Préparation de la vidéo…';

  @override
  String get notFoundMessage => 'Cette page n’existe pas ou a été déplacée.';

  @override
  String get effectNone => 'Original';

  @override
  String get effectVivid => 'Vif';

  @override
  String get effectWarm => 'Chaud';

  @override
  String get effectCool => 'Froid';

  @override
  String get effectMono => 'Noir et blanc';

  @override
  String get effectSepia => 'Sépia';

  @override
  String get effectFade => 'Fondu';

  @override
  String get effectContrast => 'Contraste';

  @override
  String get rotate => 'Pivoter';

  @override
  String get hdHint => 'HD : la photo part sans être réduite ni compressée';

  @override
  String get backupTitle => 'Sauvegarde et récupération';

  @override
  String get backupSubtitle => 'Vos discussions sur un autre appareil';

  @override
  String get backupNever => 'Aucune sauvegarde';

  @override
  String get backupExplain =>
      'Gardez une copie protégée du texte de vos discussions : vous seul pouvez l’ouvrir. Les photos, vidéos, vocaux et messages éphémères ne sont pas inclus. Une fois activée, la sauvegarde se fait chaque jour.';

  @override
  String get backupEnable => 'Activer la sauvegarde chiffrée';

  @override
  String get backupNow => 'Sauvegarder maintenant';

  @override
  String get backupShowKey => 'Voir ma clé de récupération';

  @override
  String get backupRestore => 'Restaurer mes discussions';

  @override
  String get backupRestoreAction => 'Restaurer';

  @override
  String get backupDelete => 'Supprimer la sauvegarde';

  @override
  String get backupDeleteQuestion =>
      'La copie de sauvegarde sera effacée. Vos discussions restent sur cet appareil.';

  @override
  String get backupReplaceQuestion =>
      'Une sauvegarde existe déjà. En créer une nouvelle la remplace : restaurez-la d’abord si elle vient d’un autre appareil.';

  @override
  String get backupReplace => 'Remplacer';

  @override
  String get backupKeyTitle => 'Clé de récupération';

  @override
  String get backupKeyWarning =>
      'Notez-la et gardez-la en lieu sûr. Sans elle, personne ne peut ouvrir la sauvegarde, pas même GudVib.';

  @override
  String get backupKeyNoted => 'Je l’ai notée';

  @override
  String get backupWrongKey => 'Cette clé n’ouvre pas la sauvegarde.';

  @override
  String get backupNone => 'Aucune sauvegarde à restaurer.';

  @override
  String get backupFailed => 'La sauvegarde n’a pas pu se faire. Réessayez.';

  @override
  String get newDeviceTitle => 'Nouvel appareil connecté';

  @override
  String get newDeviceMine => 'C’est moi';

  @override
  String backupSavedAt(String date) {
    return 'Dernière sauvegarde : $date';
  }

  @override
  String backupRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages restaurés',
      one: '1 message restauré',
      zero: 'Rien à ajouter : tout est déjà là.',
    );
    return '$_temp0';
  }

  @override
  String newDeviceText(String platform) {
    return 'Un appareil $platform vient de se connecter à votre compte. Si ce n’est pas vous, déconnectez-le.';
  }

  @override
  String get myData => 'Mes données';

  @override
  String get myDataSubtitle => 'Les télécharger ou supprimer mon compte';

  @override
  String get myDataKept => 'Ce que GudVib conserve';

  @override
  String get myDataAccount =>
      'Votre pseudo, votre nom, vos réglages et les groupes dont vous êtes membre.';

  @override
  String get myDataDevices => 'Vos appareils connectés.';

  @override
  String get myDataDurations =>
      'Messages non remis : 30 jours au plus. Fichiers et vocaux d’une discussion : effacés 2 jours après leur téléchargement, 10 jours au plus. Fichiers d’un canal ou d’un groupe public : 45 jours. Appels : 30 jours. Activité de sécurité : 90 jours.';

  @override
  String get myDataSealed => 'GudVib ne peut pas lire vos messages.';

  @override
  String get myDataDownload => 'Télécharger mes données';

  @override
  String get myDataSaved => 'Fichier enregistré.';

  @override
  String get deleteAccount => 'Supprimer mon compte';

  @override
  String get deleteAccountWarning =>
      'La suppression est immédiate et définitive : profil, fichiers envoyés et discussions à deux sont effacés, et cet appareil est vidé. Ce que vos contacts ont déjà reçu reste chez eux.';

  @override
  String deleteAccountType(String name) {
    return 'Pour confirmer, écrivez votre pseudo : $name';
  }

  @override
  String get deleteAccountPin => 'Code à 4 chiffres';

  @override
  String get deleteForGood => 'Supprimer définitivement';

  @override
  String get tabSpaces => 'Espaces';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get chooseFromGallery => 'Choisir dans la galerie';

  @override
  String get photoFailed => 'Impossible de lire cette photo.';

  @override
  String get report => 'Signaler';

  @override
  String reportTitle(String username) {
    return 'Signaler @$username';
  }

  @override
  String get reportSpam => 'Spam';

  @override
  String get reportHarassment => 'Harcèlement';

  @override
  String get reportImpersonation => 'Usurpation d’identité';

  @override
  String get reportIllegal => 'Contenu illégal';

  @override
  String get reportOther => 'Autre';

  @override
  String get reportDetails => 'Précisions (facultatif)';

  @override
  String get reportSend => 'Envoyer';

  @override
  String get reportSent => 'Signalement envoyé. Merci.';

  @override
  String get contactsTitle => 'Contacts';

  @override
  String get contactsOnGudVib => 'Vos contacts sur GudVib';

  @override
  String get contactsEmpty =>
      'Aucun contact pour l’instant. Cherchez quelqu’un ci-dessus, ou invitez vos proches.';

  @override
  String get saveContact => 'Ajouter à mes contacts';

  @override
  String get removeContact => 'Retirer de mes contacts';

  @override
  String get moreOptions => 'Plus d’options';

  @override
  String get notificationsClosedHint =>
      'Application fermée, la notification affiche le nom et l’aperçu, avec « Répondre » et « Marquer comme lu ». Un appel sonne en plein écran. Une discussion verrouillée ne montre pas son contenu.';

  @override
  String get notifyPreview => 'Aperçu du message';

  @override
  String get notifyPreviewHint => 'Jamais pour les discussions verrouillées';

  @override
  String get notifyVibrate => 'Vibrer';

  @override
  String get mute => 'Mettre en sourdine';

  @override
  String get unmute => 'Réactiver le son';

  @override
  String get newMessageAlert => 'Nouveau message';

  @override
  String get openAction => 'Voir';

  @override
  String get personalInfo => 'Mes informations';

  @override
  String get personalInfoPrivate =>
      'Vos connexions acceptées voient ces informations sur votre profil. Touchez l’œil pour en masquer une. Le prénom et le nom servent aussi à vous trouver par la recherche.';

  @override
  String get firstName => 'Prénom';

  @override
  String get lastName => 'Nom';

  @override
  String get city => 'Ville';

  @override
  String get email => 'E-mail';

  @override
  String get emailInvalid => 'Adresse e-mail incorrecte';

  @override
  String get birthDate => 'Date de naissance';

  @override
  String get situation => 'Situation';

  @override
  String get notSpecified => 'Non précisé';

  @override
  String get situationSingle => 'Célibataire';

  @override
  String get situationRelationship => 'En couple';

  @override
  String get situationMarried => 'Marié(e)';

  @override
  String get faqTitle => 'Questions fréquentes';

  @override
  String get faqContactsQ => 'Comment trouver quelqu’un ?';

  @override
  String get faqContactsA =>
      'Cherchez son nom, son pseudo, son adresse e-mail ou son numéro, puis envoyez une demande de connexion. Sous vos contacts, GudVib peut aussi proposer les personnes de votre répertoire, et « À proximité » montre celles qui sont près de vous et cherchent aussi.';

  @override
  String get faqEncryptionQ => 'Mes messages sont-ils privés ?';

  @override
  String get faqEncryptionA =>
      'Vos messages, vocaux, fichiers et statuts sont protégés : GudVib ne peut pas les lire. La photo de profil et le pseudo, eux, sont visibles. Aucun système n’est inviolable.';

  @override
  String get faqNotificationsQ =>
      'Pourquoi rien n’arrive quand l’application est fermée ?';

  @override
  String get faqNotificationsA =>
      'Si vous avez autorisé les notifications, votre téléphone affiche le nom et l’aperçu même quand l’application est fermée. Réglez l’aperçu dans Notifications.';

  @override
  String get faqNewPhoneQ => 'Que se passe-t-il si je change de téléphone ?';

  @override
  String get faqNewPhoneA =>
      'Connectez-vous avec le même compte Google. Pour retrouver l’historique, activez la sauvegarde avant et gardez sa clé.';

  @override
  String get faqPinQ => 'J’ai oublié mon code à 4 chiffres';

  @override
  String get faqPinA =>
      'Sur l’écran de verrouillage de l’application, touchez « Code oublié ? » puis déverrouillez votre téléphone : vous choisissez un nouveau code sans rien perdre. Pour le code de connexion au compte, la réinitialisation prend un délai, pour protéger votre compte.';

  @override
  String get faqDeleteQ => 'Comment supprimer mon compte ?';

  @override
  String get faqDeleteA =>
      'Paramètres, Confidentialité et sécurité, Confidentialité, puis « Mes données ». La suppression est définitive.';

  @override
  String get contactUs => 'Nous contacter';

  @override
  String get reportProblem => 'Signaler un problème';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get categoryHelp => 'Question';

  @override
  String get categoryBug => 'Problème';

  @override
  String get categoryIdea => 'Idée';

  @override
  String get yourMessage => 'Votre message';

  @override
  String get supportHint =>
      'N’y mettez ni code, ni mot de passe, ni message privé.';

  @override
  String get messageSent => 'Message envoyé. Merci !';

  @override
  String get wallpaperTitle => 'Fond d’écran';

  @override
  String get wallpaperAuto => 'Auto';

  @override
  String get wallpaperDefault => 'Général';

  @override
  String get wallpaperPhoto => 'Photo';

  @override
  String get inviteScan => 'Scannez pour découvrir GudVib';

  @override
  String get inviteShare => 'Partager l’invitation';

  @override
  String get inviteCopy => 'Copier le message';

  @override
  String get encryptionNoEngine =>
      'GudVib n’a pas pu démarrer correctement. Fermez l’application puis rouvrez-la.';

  @override
  String get encryptionKeysLost =>
      'Ce téléphone doit être reconnecté. Touchez « Réparer », puis reconnectez-vous.';

  @override
  String get encryptionFailed => 'La messagerie n’a pas pu démarrer.';

  @override
  String get repair => 'Réparer';

  @override
  String get broadcastNew => 'Nouveau broadcast';

  @override
  String get broadcastName => 'Nom (facultatif)';

  @override
  String get broadcastHint =>
      'Écrivez une fois : chacun reçoit le message dans sa discussion avec vous, sans voir les autres. Jusqu’à 200 personnes.';

  @override
  String broadcastSent(int reached, int total) {
    return 'Envoyé à $reached sur $total';
  }

  @override
  String get subscription => 'Abonnement';

  @override
  String get premiumSoon => 'Le paiement n’est pas encore ouvert.';

  @override
  String get planFree => 'Gratuit';

  @override
  String get freeEncrypted => 'Messages et appels chiffrés';

  @override
  String get freeVideo => 'Vidéos jusqu’à 100 Mo';

  @override
  String get freeBroadcast => 'Broadcast jusqu’à 200 personnes';

  @override
  String get freeStatus => 'Statuts visibles 24 heures';

  @override
  String get premiumBadge => 'Badge de vérification';

  @override
  String get premiumVideo => 'Vidéos jusqu’à 250 Mo';

  @override
  String get premiumBroadcast => 'Broadcast sans limite de personnes';

  @override
  String get premiumStatus => 'Statuts jusqu’à 7 jours';

  @override
  String get premiumStyles => 'Plus de polices, de dégradés et d’animations';

  @override
  String get notSecure => 'Non protégé';

  @override
  String get pageError => 'La page ne s’est pas chargée.';

  @override
  String get browserForward => 'Suivant';

  @override
  String get browserOutside => 'Ouvrir dans le navigateur';

  @override
  String get linkPreviews => 'Aperçu des liens';

  @override
  String get linkPreviewsHint =>
      'Votre téléphone lit la page avant l’envoi ; le destinataire ne contacte pas le site.';

  @override
  String get captureChats => 'Autoriser les captures de nos discussions';

  @override
  String get captureStatuses => 'Autoriser les captures de mes statuts';

  @override
  String get captureProfile => 'Autoriser les captures de mon profil';

  @override
  String get captureHint =>
      'Le blocage n’agit que sur les téléphones Android, et n’empêche pas de photographier l’écran avec un autre appareil. Pour une discussion, il s’applique dès votre prochain message.';

  @override
  String get viewPhoto => 'Voir la photo';

  @override
  String get accountsHint =>
      'Les notifications n’arrivent que pour le compte affiché.';

  @override
  String get switchAccount => 'Changer de compte';

  @override
  String get accountPin => 'Mot de passe (PIN)';

  @override
  String get accountRecovery => 'Récupération du compte';

  @override
  String get accountRecoveryHint => 'Par votre compte Google';

  @override
  String get accountRecoveryText =>
      'Votre compte GudVib se récupère en vous connectant avec la même adresse Google : gardez-la accessible. Sur un nouveau téléphone, GudVib demande aussi votre PIN ; s’il est oublié, sa réinitialisation est proposée à l’écran du PIN. Les messages, eux, se récupèrent avec la sauvegarde.';

  @override
  String get addAccount => 'Ajouter un compte';

  @override
  String get messageSound => 'Son des messages';

  @override
  String get soundNone => 'Aucun';

  @override
  String get chatBackup => 'Sauvegarde des discussions';

  @override
  String get networkUsage => 'Utilisation du réseau';

  @override
  String get bytesSent => 'Envoyé';

  @override
  String get bytesReceived => 'Reçu';

  @override
  String get bytesTotal => 'Total';

  @override
  String get networkUsageHint =>
      'Messages, photos et fichiers de GudVib. Les appels et les pages ouvertes dans le navigateur ne sont pas comptés.';

  @override
  String get reset => 'Remettre à zéro';

  @override
  String get proxy => 'Proxy';

  @override
  String get proxyHint =>
      'Faites passer les messages et fichiers de GudVib par un serveur proxy. Les appels et le navigateur intégré ne l’utilisent pas.';

  @override
  String get proxyAddress => 'Adresse et port';

  @override
  String get proxyInvalid =>
      'Écrivez une adresse suivie d’un port, par exemple 192.168.1.10:8080.';

  @override
  String get proxyOn => 'Proxy activé';

  @override
  String get proxyOff => 'Proxy désactivé';

  @override
  String get proxyRemove => 'Retirer le proxy';

  @override
  String get chatHistory => 'Historique des discussions';

  @override
  String get chatHistoryHint =>
      'L’historique n’est que sur cet appareil. Exportez une discussion, ou videz tout.';

  @override
  String get clearAllChats => 'Effacer toutes les discussions';

  @override
  String get clearAllChatsQuestion =>
      'Tous les messages seront effacés de cet appareil. C’est définitif.';

  @override
  String get transferChats => 'Transférer les discussions';

  @override
  String get transferChatsHint =>
      'Sauvegardez ici, restaurez sur le nouveau téléphone';

  @override
  String get ephemeralHint =>
      'Pour mes discussions à deux qui n’ont pas leur propre réglage.';

  @override
  String get appColor => 'Thème de l’application';

  @override
  String get bubbles => 'Bulles de discussion';

  @override
  String get appIcon => 'Icône de l’application';

  @override
  String get appIconHint =>
      'Les trois dernières sont discrètes : icône et nom changent sur l’écran d’accueil. Les réglages du téléphone affichent toujours GudVib.';

  @override
  String get appIconChanged =>
      'Icône changée. Elle peut mettre un moment à apparaître.';

  @override
  String get appIconFailed => 'Ce téléphone n’a pas accepté la nouvelle icône.';

  @override
  String get iconNotes => 'Notes';

  @override
  String get iconCalculator => 'Calculatrice';

  @override
  String get iconWeather => 'Météo';

  @override
  String get wallpaperLight => 'Clair';

  @override
  String get wallpaperDark => 'Sombre';

  @override
  String get channels => 'Canaux';

  @override
  String get createChannel => 'Créer un canal';

  @override
  String get findChannels => 'Trouver des canaux';

  @override
  String get noChannels =>
      'Vous ne suivez aucun canal. Créez le vôtre ou cherchez-en un.';

  @override
  String get channelsFailed => 'Les canaux ne se chargent pas.';

  @override
  String get channelName => 'Nom du canal';

  @override
  String get channelAbout => 'Description';

  @override
  String get channelPublicHint =>
      'Tout le monde peut le trouver et s’y abonner.';

  @override
  String get channelHandle => 'Identifiant du canal';

  @override
  String get channelHandleTaken => 'Cet identifiant est déjà pris.';

  @override
  String get channelFieldsError =>
      'Donnez un nom, et pour un canal public un identifiant de 3 à 30 lettres, chiffres, points ou _ commençant par une lettre.';

  @override
  String get channelNotEncrypted =>
      'Un canal n’est pas chiffré de bout en bout : c’est une diffusion publique que GudVib peut lire et modérer. Vos discussions et groupes restent chiffrés.';

  @override
  String get channelNotEncryptedShort => 'non chiffré de bout en bout';

  @override
  String get channelSearchHint => 'Nom ou @identifiant';

  @override
  String get noChannelFound => 'Aucun canal trouvé.';

  @override
  String get channelGone => 'Ce canal n’existe plus ou est privé.';

  @override
  String get channelNoPost => 'Aucune publication pour le moment.';

  @override
  String get channelOlder => 'Voir les précédentes';

  @override
  String get channelSubscribe => 'S’abonner';

  @override
  String get channelUnsubscribe => 'Se désabonner de ce canal';

  @override
  String get channelInfo => 'Infos du canal';

  @override
  String get channelSign => 'Signer';

  @override
  String get channelAllowComments => 'Commentaires';

  @override
  String get channelAllowReactions => 'Réactions';

  @override
  String get channelAllowSharing => 'Autoriser le partage';

  @override
  String get channelSchedule => 'Programmer';

  @override
  String get channelScheduled => 'programmée';

  @override
  String get channelEdited => 'modifiée';

  @override
  String get channelWrite => 'Écrire une publication';

  @override
  String get channelPublish => 'Publier';

  @override
  String get channelEdit => 'Modifier';

  @override
  String get channelDeletePost => 'Supprimer cette publication pour tous ?';

  @override
  String get channelPostMenu => 'Options de la publication';

  @override
  String get channelAddReaction => 'Réagir';

  @override
  String get channelComments => 'Commentaires';

  @override
  String get channelComment => 'Commenter';

  @override
  String get channelSubscribeToComment => 'Abonnez-vous pour commenter.';

  @override
  String get channelReport => 'Signaler';

  @override
  String get channelReported => 'Signalement envoyé. Merci.';

  @override
  String get reasonSpam => 'Spam';

  @override
  String get reasonAbuse => 'Harcèlement ou haine';

  @override
  String get reasonIllegal => 'Contenu illégal';

  @override
  String get reasonSexual => 'Contenu sexuel';

  @override
  String get reasonViolence => 'Violence';

  @override
  String get reasonOther => 'Autre';

  @override
  String get channelMute => 'Mettre en sourdine';

  @override
  String get channelAdmins => 'Administrateurs';

  @override
  String get channelAdminUsername => 'Pseudo d’un abonné';

  @override
  String get channelMakeAdmin => 'Nommer';

  @override
  String get channelRemoveAdmin => 'Retirer';

  @override
  String get channelAdminSaved => 'Enregistré';

  @override
  String get channelDelete => 'Supprimer le canal';

  @override
  String get channelDeleteQuestion =>
      'Le canal et toutes ses publications seront supprimés pour tout le monde.';

  @override
  String subscriberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abonnés',
      one: '1 abonné',
      zero: 'aucun abonné',
    );
    return '$_temp0';
  }

  @override
  String channelCommentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count commentaires',
      one: '1 commentaire',
      zero: 'Commenter',
    );
    return '$_temp0';
  }

  @override
  String get share => 'Partager';

  @override
  String get delete => 'Supprimer';

  @override
  String get channelFollower => 'Abonné';

  @override
  String get channelsEmptyTitle => 'Aucun canal';

  @override
  String get phoneNumber => 'Numéro de téléphone (facultatif)';

  @override
  String get phoneHint =>
      'Avec l’indicatif du pays. Ceux qui le connaissent pourront vous trouver.';

  @override
  String phoneSaved(String end) {
    return 'Enregistré : numéro finissant par $end. Saisissez-en un autre pour le changer.';
  }

  @override
  String get phoneInvalid =>
      'Numéro non valide : commencez par + et l’indicatif du pays.';

  @override
  String get searchTitle => 'Rechercher';

  @override
  String get searchPeopleSection => 'Personnes';

  @override
  String get searchGroupsSection => 'Mes groupes';

  @override
  String get searchChannelsSection => 'Canaux';

  @override
  String get searchHelp =>
      'Au moins 3 caractères : nom complet, pseudo, adresse e-mail ou numéro (+…).';

  @override
  String get requestSend => 'Envoyer une demande de connexion';

  @override
  String get requestSent => 'Demande de connexion envoyée';

  @override
  String get requestCancel => 'Annuler la demande';

  @override
  String get requestAccept => 'Accepter';

  @override
  String get requestRefuse => 'Refuser';

  @override
  String get requestAccepted => 'Connexion acceptée : vous pouvez communiquer.';

  @override
  String get requestsTitle => 'Demandes de connexion';

  @override
  String get segmentPrivate => 'Privés';

  @override
  String get segmentPublic => 'Publics';

  @override
  String get findGroups => 'Trouver un groupe public';

  @override
  String get createPublicGroup => 'Créer un groupe public';

  @override
  String get publicGroupsEmptyTitle => 'Aucun groupe public';

  @override
  String get noPublicGroups => 'Créez-en un, ou rejoignez-en un.';

  @override
  String get noPublicGroupFound => 'Aucun groupe public trouvé.';

  @override
  String get publicGroupHandle => 'Identifiant du groupe';

  @override
  String get publicGroupHint =>
      'Tout le monde peut le trouver et le rejoindre.';

  @override
  String get publicGroupNotEncrypted =>
      'Un groupe public n’est pas chiffré de bout en bout : tout le monde peut y entrer, et GudVib peut le lire et le modérer. Vos discussions et groupes privés restent chiffrés.';

  @override
  String get groupJoin => 'Rejoindre';

  @override
  String get groupRemoved => 'Vous avez été retiré de ce groupe.';

  @override
  String get groupFull => 'Ce groupe est complet (5 000 membres).';

  @override
  String get groupExpel => 'Retirer du groupe';

  @override
  String groupExpelQuestion(String name) {
    return 'Retirer $name ? Cette personne ne pourra plus revenir.';
  }

  @override
  String get groupWrite => 'Écrire un message';

  @override
  String get groupSend => 'Envoyer';

  @override
  String get groupNoMessage => 'Aucun message pour le moment.';

  @override
  String get groupDelete => 'Supprimer le groupe';

  @override
  String get groupDeleteQuestion =>
      'Le groupe et tous ses messages seront supprimés pour tout le monde.';

  @override
  String get groupLeave => 'Quitter le groupe';

  @override
  String get openComments => 'Autoriser les commentaires';

  @override
  String get closeComments => 'Fermer les commentaires';

  @override
  String get groupPrivate => 'Privé';

  @override
  String get groupPublic => 'Public';

  @override
  String get privateGroupHint => 'Chiffré. Vous n’ajoutez que vos contacts.';

  @override
  String get channelLimit =>
      'Sans abonnement, vous pouvez créer 20 canaux au plus.';

  @override
  String get groupLimit =>
      'Sans abonnement, vous pouvez créer 20 groupes au plus.';

  @override
  String get discover => 'Découvrir';

  @override
  String get nothingFound => 'Aucun résultat';

  @override
  String get newSpace => 'Créer';

  @override
  String get kindGroup => 'Groupe';

  @override
  String get kindChannel => 'Canal';

  @override
  String get forward => 'Transférer';

  @override
  String get forwardTo => 'Transférer à';

  @override
  String get renameContact => 'Modifier le nom';

  @override
  String get renameContactNote => 'Visible par vous seulement';

  @override
  String get forwardedMark => 'Transféré';

  @override
  String get forwarded => 'Message transféré';

  @override
  String get archive => 'Archiver';

  @override
  String get unarchive => 'Désarchiver';

  @override
  String get sharedMedia => 'Médias, documents et liens';

  @override
  String get sharedPhotos => 'Médias';

  @override
  String get sharedDocuments => 'Documents';

  @override
  String get sharedLinks => 'Liens';

  @override
  String get nothingShared => 'Rien de partagé';

  @override
  String archivedChats(int count) {
    return 'Archivées ($count)';
  }

  @override
  String get liveNow => 'En direct';

  @override
  String get startLive => 'Lancer un direct';

  @override
  String get liveSetupTitle => 'Nouveau direct';

  @override
  String get liveVideo => 'Vidéo';

  @override
  String get liveAudio => 'Audio';

  @override
  String get liveTitleHint => 'Titre (facultatif)';

  @override
  String liveAudience(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count connexions seront prévenues',
      one: '1 connexion sera prévenue',
    );
    return '$_temp0, selon votre confidentialité des statuts.';
  }

  @override
  String get liveNoAudience =>
      'Personne ne recevrait ce direct : ajoutez une connexion ou changez la confidentialité des statuts.';

  @override
  String get liveEncrypted => 'Chiffré de bout en bout. Rien n’est enregistré.';

  @override
  String get liveStartAction => 'Démarrer le direct';

  @override
  String get liveBadge => 'EN DIRECT';

  @override
  String liveViewers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spectateurs',
      one: '1 spectateur',
      zero: 'Aucun spectateur',
    );
    return '$_temp0';
  }

  @override
  String get liveCommentHint => 'Commenter…';

  @override
  String get liveSend => 'Envoyer le commentaire';

  @override
  String get liveHeart => 'J’aime';

  @override
  String get liveEndTitle => 'Terminer le direct ?';

  @override
  String get liveEndBody => 'Tous les spectateurs seront déconnectés.';

  @override
  String get liveEndAction => 'Terminer le direct';

  @override
  String get liveLeave => 'Quitter le direct';

  @override
  String get liveEnded => 'Le direct est terminé';

  @override
  String get liveInterrupted => 'Direct interrompu, en attente…';

  @override
  String get liveConnecting => 'Connexion…';

  @override
  String get liveOff => 'Les directs ne sont pas disponibles pour le moment';

  @override
  String get liveFailed => 'Impossible d’ouvrir le direct.';

  @override
  String get liveMediaRefused => 'Micro ou caméra non autorisés.';

  @override
  String get liveUnreadable =>
      'Le son et l’image ne peuvent pas être lus sur cet appareil.';

  @override
  String liveStarted(String name) {
    return '$name est en direct';
  }

  @override
  String get liveWatch => 'Regarder';

  @override
  String get liveAsk => 'Demander à rejoindre';

  @override
  String get liveAskBody =>
      'Les autres spectateurs vous verront et vous entendront.';

  @override
  String get liveAskBodyVoice => 'Les autres spectateurs vous entendront.';

  @override
  String get liveAskCamera => 'Avec la caméra';

  @override
  String get liveAskVoice => 'Voix seulement';

  @override
  String get liveAskCancel => 'Annuler la demande';

  @override
  String get liveAsked => 'Demande envoyée';

  @override
  String liveWants(String name) {
    return '$name demande à rejoindre';
  }

  @override
  String liveWantsVoice(String name) {
    return '$name demande à parler';
  }

  @override
  String get liveRefused => 'Votre demande n’a pas été acceptée.';

  @override
  String get liveStageFull => 'Scène complète';

  @override
  String liveRemoveGuest(String name) {
    return 'Retirer $name du direct';
  }

  @override
  String get liveStepDown => 'Quitter la scène';

  @override
  String premiumActiveUntil(String date) {
    return 'Premium actif jusqu’au $date';
  }

  @override
  String premiumMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '1 mois',
    );
    return '$_temp0';
  }

  @override
  String payAmount(String amount) {
    return 'Payer $amount';
  }

  @override
  String get payMethod => 'Moyen de paiement';

  @override
  String get payCard => 'Carte bancaire';

  @override
  String get payNote =>
      'Le paiement se fait sur la page de Plop Plop : GudVib ne voit jamais votre numéro de carte ou de compte.';

  @override
  String get payCardNote =>
      'La carte est débitée en dollars américains, au taux de Plop Plop.';

  @override
  String get payPending => 'Paiement en attente';

  @override
  String get payCheck => 'Vérifier';

  @override
  String get payConfirmed => 'Paiement confirmé. Merci.';

  @override
  String get payNotYet => 'Le paiement n’est pas encore confirmé.';

  @override
  String get payFailed => 'Le paiement n’a pas pu être ouvert. Réessayez.';

  @override
  String statusDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '24 h',
    );
    return '$_temp0';
  }

  @override
  String get premiumYear => '1 an';

  @override
  String get administration => 'Administration';

  @override
  String get giftCode => 'Code cadeau';

  @override
  String get giftHave => 'J’ai un code cadeau';

  @override
  String get giftUse => 'Activer';

  @override
  String get giftDone => 'Code accepté, Premium est activé.';

  @override
  String get giftInvalid => 'Ce code n’existe pas ou n’est plus valable.';

  @override
  String get giftUsed => 'Vous avez déjà utilisé ce code.';

  @override
  String lastSeenToday(String time) {
    return 'Vu aujourd’hui à $time';
  }

  @override
  String lastSeenYesterday(String time) {
    return 'Vu hier à $time';
  }

  @override
  String lastSeenOn(String date) {
    return 'Vu le $date';
  }

  @override
  String get presenceHint =>
      '« Contacts » désigne vos connexions. Si vous la masquez à tous, vous ne verrez plus celle des autres.';

  @override
  String get waitingNetwork => 'En attente du réseau…';

  @override
  String get searchContactsSection => 'Mes contacts';

  @override
  String get searchMyChannelsSection => 'Mes canaux';

  @override
  String get searchGlobalSection => 'Recherche globale';

  @override
  String peopleChosen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes choisies',
      one: '1 personne choisie',
      zero: 'Personne choisie : aucune',
    );
    return '$_temp0';
  }

  @override
  String get noContactsToChoose =>
      'Ajoutez d’abord des contacts avec la recherche.';

  @override
  String get crop => 'Recadrer';

  @override
  String get done => 'Terminé';

  @override
  String get groupDescriptionAdd => 'Ajouter une description';

  @override
  String get renameChannel => 'Renommer le canal';

  @override
  String get channelPhoto => 'Photo du canal';

  @override
  String requestReceived(String username) {
    return '$username vous demande de vous connecter';
  }

  @override
  String get profile => 'Profil';

  @override
  String awayPeer(String name) {
    return '$name n’est pas connecté à GudVib. Vos messages partiront dès son retour.';
  }

  @override
  String get awayGroup =>
      'Aucun autre membre n’est connecté. Vos messages partiront dès que possible.';

  @override
  String get preparingPhoto => 'Préparation de la photo…';

  @override
  String get cameraDenied =>
      'Autorisez l’appareil photo pour GudVib dans les réglages du téléphone.';

  @override
  String get galleryAlbums => 'Albums';

  @override
  String get payGourdesNote =>
      'MonCash, NatCash et Kashpaw débitent en gourdes, au taux du jour.';

  @override
  String get emojiNone => 'Aucun émoji trouvé';

  @override
  String get emojiRecent => 'Récents';

  @override
  String get emojiSmileys => 'Visages';

  @override
  String get emojiPeople => 'Personnes';

  @override
  String get emojiAnimals => 'Animaux et nature';

  @override
  String get emojiFood => 'Nourriture';

  @override
  String get emojiTravel => 'Voyages';

  @override
  String get emojiActivities => 'Activités';

  @override
  String get emojiObjects => 'Objets';

  @override
  String get emojiSymbols => 'Symboles';

  @override
  String get emojiFlags => 'Drapeaux';

  @override
  String get emojiMore => 'Autre émoji';

  @override
  String get livePremium =>
      'Seuls les abonnés GudVib Premium peuvent lancer un direct. Tout le monde peut les regarder.';

  @override
  String statusShared(String name) {
    return '$name a repartagé votre statut';
  }

  @override
  String get backgroundReceive => 'Maintenir l’application active';

  @override
  String get backgroundAllowed =>
      'Autorisé : le téléphone ne met pas GudVib en veille.';

  @override
  String get backgroundAsk =>
      'Le téléphone peut mettre GudVib en veille et retenir les notifications. Touchez pour l’autoriser.';

  @override
  String get backgroundWhy =>
      'Pour que les messages et les appels arrivent même application fermée, autorisez GudVib à rester actif. Sur certains téléphones (Tecno, Infinix, itel, Xiaomi…), activez aussi « Démarrage automatique » dans les réglages du téléphone.';

  @override
  String get backgroundAllow => 'Autoriser';

  @override
  String get backgroundLater => 'Plus tard';

  @override
  String get suggestions => 'Suggestions';

  @override
  String get suggestionsNone =>
      'Personne de votre répertoire à proposer pour le moment.';

  @override
  String get phonebookTitle => 'Retrouvez vos proches';

  @override
  String get phonebookWhy =>
      'GudVib compare les numéros de votre répertoire avec ceux des comptes. Seules des empreintes illisibles sont gardées, ni noms ni numéros, et vous pouvez arrêter quand vous voulez.';

  @override
  String get phonebookAllow => 'Utiliser mon répertoire';

  @override
  String get phonebookRefused =>
      'Accès au répertoire refusé. Vous pouvez l’autoriser dans les réglages du téléphone.';

  @override
  String get phonebookStop => 'Ne plus utiliser mon répertoire';

  @override
  String get phonebookAddNumber =>
      'Ajoutez votre numéro pour que vos proches vous trouvent aussi';

  @override
  String get connect => 'Se connecter';

  @override
  String get nearby => 'À proximité';

  @override
  String get nearbyWhy =>
      'Cherchez autour de vous : dès lors, les personnes proches peuvent vous trouver. Elles voient votre nom et que vous êtes à moins de 1 ou 5 km, jamais votre position exacte. Réglage dans Confidentialité.';

  @override
  String get nearbyNoPhone =>
      'Cette fonction demande un téléphone avec localisation.';

  @override
  String get nearbySearch => 'Chercher autour de moi';

  @override
  String get nearbyAgain => 'Chercher à nouveau';

  @override
  String get nearbyNone => 'Personne à proximité pour le moment.';

  @override
  String get positionRefused =>
      'Accès à la position refusé. Vous pouvez l’autoriser dans les réglages du téléphone.';

  @override
  String get positionOff =>
      'Activez la localisation du téléphone, puis réessayez.';

  @override
  String get positionUnknown =>
      'Position introuvable pour le moment. Réessayez près d’une fenêtre ou dehors.';

  @override
  String get position => 'Position';

  @override
  String get positionSend => 'Envoyer ma position';

  @override
  String get positionMap => 'Ouvrir la carte';

  @override
  String nearbyWithin(int km) {
    return 'à moins de $km km';
  }

  @override
  String get tickWaiting => 'En attente du réseau';

  @override
  String get tickSent => 'Envoyé';

  @override
  String get tickDelivered => 'Reçu';

  @override
  String get tickRead => 'Lu';

  @override
  String get dataNetworkSpace => 'Réseau et espace';

  @override
  String get spaceUsed => 'Espace utilisé';

  @override
  String get dataUsed => 'Données utilisées';

  @override
  String get mediaPlace => 'Emplacement des médias';

  @override
  String get placePhone => 'Téléphone';

  @override
  String get placeCard => 'Carte SD';

  @override
  String get noCard => 'Aucune carte SD détectée dans ce téléphone.';

  @override
  String get mediaPlaceHint =>
      'Le dossier GudVib de vos fichiers : photos, vidéos, documents et messages vocaux. Les messages restent dans le téléphone.';

  @override
  String get mediaMoving => 'Déplacement des fichiers…';

  @override
  String get autoDownloadTitle => 'Téléchargement automatique';

  @override
  String get onMobile => 'Avec les données mobiles';

  @override
  String get onWifi => 'En Wi-Fi';

  @override
  String get onRoaming => 'En itinérance';

  @override
  String get autoDownloadReset => 'Rétablir les réglages d’origine';

  @override
  String get rulePhotos => 'Photos';

  @override
  String get ruleVideos => 'Vidéos';

  @override
  String get ruleFiles => 'Documents';

  @override
  String get ruleMax => 'Taille maximale des vidéos et documents';

  @override
  String get ruleMaxVideo => 'Taille maximale des vidéos';

  @override
  String get ruleOff => 'Désactivé';

  @override
  String get ruleNothing => 'Rien';

  @override
  String get galleryTitle => 'Afficher dans la galerie';

  @override
  String get galleryHint =>
      'Tout est rangé dans le dossier GudVib de vos fichiers. Ce réglage décide ce que la galerie affiche. Les messages éphémères ou protégés n’y vont jamais.';

  @override
  String get streamTitle => 'Lire les vidéos pendant le téléchargement';

  @override
  String get streamHint =>
      'La lecture commence sans attendre la fin du fichier.';

  @override
  String get callsData => 'Économiser les données des appels';

  @override
  String get saverNever => 'Jamais';

  @override
  String get saverRoaming => 'En itinérance';

  @override
  String get saverMobile => 'Sur données mobiles';

  @override
  String get saverAlways => 'Toujours';

  @override
  String get saverHint =>
      'Le son et l’image que vous envoyez sont plus petits.';

  @override
  String sizeMb(int n) {
    return '$n Mo';
  }

  @override
  String get positionMine => 'Ma position';

  @override
  String get positionAdjust => 'Déplacez la carte pour ajuster le point.';

  @override
  String get positionExternal => 'Ouvrir dans Google Maps';

  @override
  String get groupMember => 'Membre';

  @override
  String get groupAdminUsername => 'Pseudo d’un membre';

  @override
  String get changeWallpaper => 'Changer le fond d’écran';

  @override
  String get colorThemes => 'Thèmes de couleur';

  @override
  String themeNumber(int n) {
    return 'Thème $n';
  }

  @override
  String get nightSwitch => 'Mode nuit';

  @override
  String get autoNight => 'Mode nuit automatique';

  @override
  String get autoNightHint => 'Suit le réglage du téléphone';

  @override
  String get bubbleCorners => 'Coins des messages';

  @override
  String get listView => 'Vue de la liste des discussions';

  @override
  String get twoLines => 'Deux lignes';

  @override
  String get threeLines => 'Trois lignes';

  @override
  String get previewName => 'Nadia';

  @override
  String get previewHello => 'Salut ! 👋';

  @override
  String get previewQuestion => 'Tu sais quelle heure il est ?';

  @override
  String get previewAnswer => 'C’est le matin à Tokyo 😎';

  @override
  String get swipeTitle => 'Geste de glissement sur la liste';

  @override
  String get swipeHint =>
      'Choisissez ce qui se passe quand vous glissez une discussion vers la gauche.';

  @override
  String get swipeNone => 'Aucune action';

  @override
  String get ownBrowser => 'Navigateur intégré';

  @override
  String get ownBrowserHint => 'Ouvrir les liens dans GudVib';

  @override
  String get mediaSounds => 'Médias et sons';

  @override
  String get tapForNext => 'Toucher le bord pour le média suivant';

  @override
  String get tapForNextHint =>
      'Touchez le côté d’une photo pour passer à la précédente ou à la suivante.';

  @override
  String get raiseToListen => 'Approcher de l’oreille pour écouter';

  @override
  String get raiseToListenHint =>
      'Le vocal en lecture passe dans l’écouteur quand le téléphone est à l’oreille.';

  @override
  String get raiseToTalk => 'Porter à l’oreille pour parler';

  @override
  String get raiseToTalkHint =>
      'Dans une discussion, un vocal s’enregistre quand le téléphone est à l’oreille.';

  @override
  String get pauseForRecording => 'Couper la musique pendant l’enregistrement';

  @override
  String get pauseForVoice => 'Couper la musique pendant l’écoute d’un vocal';

  @override
  String get microphone => 'Micro des messages vocaux';

  @override
  String get microphoneAuto => 'Automatique';

  @override
  String get otherSettings => 'Autres réglages';

  @override
  String get distanceUnits => 'Unités de distance';

  @override
  String get unitsAuto => 'Automatique';

  @override
  String get unitsKm => 'Kilomètres';

  @override
  String get unitsMiles => 'Miles';

  @override
  String nearbyWithinMiles(String miles) {
    return 'à moins de $miles mi';
  }

  @override
  String get previousMedia => 'Média précédent';

  @override
  String get nextMedia => 'Média suivant';

  @override
  String get swipePin => 'Épingler';

  @override
  String get swipeUnpin => 'Détacher';

  @override
  String get swipeMute => 'Sourdine';

  @override
  String get swipeUnmute => 'Son activé';

  @override
  String get swipeClear => 'Effacer';

  @override
  String get nameColour => 'Couleur de mon nom';

  @override
  String get nameColourHint =>
      'Les autres la voient quand vous écrivez dans un groupe.';

  @override
  String colourNumber(int n) {
    return 'Couleur $n';
  }

  @override
  String get adultOnly => 'Réservé aux adultes (18+)';

  @override
  String get adultOnlyHint =>
      'N\'apparaît dans la recherche que chez ceux qui demandent ce contenu.';

  @override
  String get adultRefused => 'Réservé aux adultes.';

  @override
  String get showAdult => 'Afficher le contenu 18+';

  @override
  String get showAdultHint =>
      'Canaux et groupes 18+ dans la recherche. Demande une date de naissance de 18 ans ou plus.';

  @override
  String get directShare => 'Partage direct';

  @override
  String get directShareHint =>
      'Vos discussions récentes apparaissent dans le menu Partager du téléphone. Aucune si l\'application est protégée par un code ou porte une icône discrète.';

  @override
  String get shareTo => 'Envoyer à';

  @override
  String get shareMessage => 'Message';

  @override
  String get shareMissed => 'Certains éléments n\'ont pas pu être lus.';

  @override
  String get shareSomeFailed => 'Tout n\'a pas pu être envoyé.';

  @override
  String get notifScreenTitle => 'Notifications et sons';

  @override
  String get notifFrom => 'Afficher les notifications de';

  @override
  String get allAccounts => 'Tous les comptes';

  @override
  String get allAccountsHint =>
      'Désactivez pour ne recevoir que les notifications du compte que vous utilisez.';

  @override
  String get notifFor => 'Notifications pour les échanges';

  @override
  String get privateChats => 'Discussions privées';

  @override
  String get channelsKind => 'Canaux et groupes publics';

  @override
  String get statusesKind => 'Statuts';

  @override
  String get reactionsKind => 'Réactions';

  @override
  String get requestsKind => 'Demandes de connexion';

  @override
  String get tapToChange => 'Touchez pour changer';

  @override
  String get notifOn => 'Activées';

  @override
  String get notifOff => 'Désactivées';

  @override
  String exceptionCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n exceptions',
      one: '1 exception',
    );
    return '$_temp0';
  }

  @override
  String get callVibrate => 'Vibreur';

  @override
  String get ringtoneLabel => 'Sonnerie';

  @override
  String get byDefault => 'Par défaut';

  @override
  String get vibrateOff => 'Désactivé';

  @override
  String get counterTitle => 'Compteur de notifications';

  @override
  String get counterNote => 'Le nombre affiché sur l’onglet Discussions.';

  @override
  String get badgeShow => 'Afficher le compteur';

  @override
  String get badgeMuted => 'Inclure les discussions en sourdine';

  @override
  String get badgeMessages => 'Compter les messages non lus';

  @override
  String get inAppTitle => 'Dans l’application';

  @override
  String get inAppSounds => 'Sons dans l’application';

  @override
  String get inAppVibrate => 'Vibrations dans l’application';

  @override
  String get inAppPreview => 'Aperçu dans l’application';

  @override
  String get chatSounds => 'Sons dans la discussion';

  @override
  String get inAppBanner => 'Notifications à l’écran';

  @override
  String get inAppBannerHint =>
      'Les afficher pendant que vous êtes dans l’application.';

  @override
  String get eventsTitle => 'Évènements';

  @override
  String get contactJoined => 'Un contact a rejoint GudVib';

  @override
  String get contactJoinedHint =>
      'Un numéro de vos contacts, si les suggestions sont activées.';

  @override
  String get pinnedMessages => 'Messages épinglés';

  @override
  String get othersTitle => 'Autres';

  @override
  String get repeatNotifications => 'Répéter les notifications';

  @override
  String get repeatHint =>
      'Trois fois au plus, tant qu’un message n’est pas lu et que GudVib reste ouvert.';

  @override
  String get never => 'Jamais';

  @override
  String minutesCount(int n) {
    return '$n min';
  }

  @override
  String hoursCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n heures',
      one: '1 heure',
    );
    return '$_temp0';
  }

  @override
  String get resetTitle => 'Réinitialiser';

  @override
  String get resetAll => 'Réinitialiser toutes les notifications';

  @override
  String get resetAllHint =>
      'Annule vos réglages de notifications, y compris les exceptions des discussions, groupes, canaux et statuts.';

  @override
  String get resetDone => 'Notifications réinitialisées';

  @override
  String get exceptionsTitle => 'Exceptions';

  @override
  String get noExceptions =>
      'Aucune. Ce que vous mettez en sourdine apparaît ici.';

  @override
  String get sameSoundAsGroups => 'Le son est celui des groupes.';

  @override
  String get pinNotShared =>
      'Épinglé sur ce téléphone seulement : l’envoi a échoué.';

  @override
  String get adultAskBirth =>
      'Indiquez votre date de naissance pour continuer. Elle reste privée.';

  @override
  String get adultGiveBirth => 'Indiquer ma date';

  @override
  String get adultWarningTitle => 'Contenu pour adultes';

  @override
  String get adultWarningText => 'Réservé aux 18 ans et plus.';

  @override
  String get adultEnter => 'Entrer';

  @override
  String get adultBack => 'Retour';

  @override
  String get anonymousOwner => 'Rester anonyme';

  @override
  String get anonymousOwnerHint =>
      'Les autres, administrateurs compris, voient « Admin » à la place de votre nom, sans photo ni pseudo.';

  @override
  String get anonymousNoReply =>
      'Un admin anonyme ne reçoit pas de réponse privée.';

  @override
  String get phoneSounds => 'Sons du téléphone';

  @override
  String get phoneSoundPick => 'Choisir dans le téléphone';

  @override
  String get phoneSoundsNone => 'Aucun fichier audio sur ce téléphone.';

  @override
  String get phoneSoundsRefused =>
      'Autorisez l\'accès aux fichiers audio pour les voir ici.';

  @override
  String get choose => 'Choisir';

  @override
  String get premiumLive => 'Faire des directs';

  @override
  String get payUnavailable => 'Indisponible pour le moment';

  @override
  String get updateNow => 'Mettre à jour';

  @override
  String get updateDownloading => 'Téléchargement';

  @override
  String get updateInstalling => 'Installation…';

  @override
  String get updateAllow =>
      'Autorisez GudVib à installer ses mises à jour, puis touchez à nouveau « Mettre à jour ».';

  @override
  String get updateFailed =>
      'La mise à jour n’a pas pu être installée. Réessayez.';

  @override
  String get phoneCopyTitle => 'Sur ce téléphone';

  @override
  String get phoneCopyExplain =>
      'Vos messages et médias sont aussi gardés, chiffrés, dans le dossier Documents/GudVib que l’application crée elle-même. Ils y restent si vous désinstallez GudVib. Ils sont perdus si vous changez de téléphone ou le réinitialisez.';

  @override
  String get phoneCopyChoose => 'Choisir le dossier';

  @override
  String get phoneCopyHint =>
      'Après une réinstallation, touchez « Retrouver mes messages » et confirmez ce dossier : Android l’exige.';

  @override
  String get phoneCopyLater => 'Plus tard';

  @override
  String get phoneCopyFailed =>
      'Ce dossier n’a pas pu être utilisé. Choisissez-en un autre.';

  @override
  String get noticeMarkRead => 'Marquer comme lu';

  @override
  String get noticeDecline => 'Refuser';

  @override
  String get noticeAnswer => 'Répondre';

  @override
  String get phoneCopyFound =>
      'Une copie de vos messages est restée sur ce téléphone. Pour la retrouver, confirmez le dossier Documents/GudVib : Android l’exige après une réinstallation.';

  @override
  String get phoneCopyFind => 'Retrouver mes messages';

  @override
  String get phoneCopyPick =>
      'Vos messages et médias peuvent aussi être gardés, chiffrés, dans un dossier de votre téléphone, qui reste si vous désinstallez GudVib. Cette version d’Android vous demande de choisir ce dossier.';

  @override
  String get nearbyFindMe => 'Me trouver à proximité';

  @override
  String get nearbyFindMeHint =>
      'Actif dès que vous cherchez autour de vous : les personnes proches voient votre nom et une distance, jamais votre position exacte.';

  @override
  String get appLockHint =>
      'Code PIN et empreinte digitale, pour l’application et les discussions';

  @override
  String get aboutIntro =>
      'GudVib est une messagerie pour écrire, appeler et partager, sans numéro de téléphone : un compte Google et un pseudo suffisent.';

  @override
  String get aboutDoes => 'Ce que vous pouvez faire';

  @override
  String get aboutChats => 'Discussions';

  @override
  String get aboutChatsText =>
      'Messages, photos, vidéos, fichiers et vocaux. Réponses, réactions, messages éphémères et position.';

  @override
  String get aboutGroups => 'Groupes et canaux';

  @override
  String get aboutGroupsText =>
      'Des groupes privés ou publics, et des canaux auxquels s’abonner.';

  @override
  String get aboutStatuses => 'Statuts et directs';

  @override
  String get aboutStatusesText =>
      'Des statuts qui disparaissent, en texte, photo ou vidéo, et des directs.';

  @override
  String get aboutCalls => 'Appels et réunions';

  @override
  String get aboutCallsText => 'En audio ou en vidéo, à deux ou à plusieurs.';

  @override
  String get aboutPeople => 'Retrouver ses proches';

  @override
  String get aboutPeopleText =>
      'Par le nom, le pseudo, l’adresse e-mail ou le numéro, par votre répertoire ou « À proximité ».';

  @override
  String get aboutPrivacy => 'Vos messages';

  @override
  String get aboutPrivacyText =>
      'Les discussions, les groupes privés, les appels et les directs sont chiffrés de bout en bout : GudVib ne peut pas les lire. Les groupes publics, les canaux et les comptes officiels ne le sont pas. Aucun système n’est inviolable, et la personne qui reçoit un message peut le copier.\n\nPas de publicité ciblée ni de traceur publicitaire. Vous pouvez verrouiller l’application ou une discussion par un code ou votre empreinte.';

  @override
  String get aboutPremiumText =>
      'GudVib est gratuit. Premium ajoute : les directs, un badge de vérification, des vidéos jusqu’à 250 Mo, des statuts jusqu’à 7 jours, plus de styles, le broadcast sans limite et plus de 20 canaux et groupes.';

  @override
  String get aboutHelp =>
      'Pour une question, un problème ou une idée, écrivez-nous depuis « Aide & Support », où se trouve aussi la politique de confidentialité.';

  @override
  String get aboutSite => 'Site de GudVib';

  @override
  String get lockAfter => 'Demander le code';

  @override
  String get lockAtOnce => 'Aussitôt';

  @override
  String lockMinutes(int count) {
    return 'Après $count min';
  }

  @override
  String get lockOneHour => 'Après 1 heure';

  @override
  String get updateCurrent => 'Vous avez déjà cette version.';

  @override
  String get cardTile => 'Sondage, liste';

  @override
  String get cardNew => 'Sondage ou liste';

  @override
  String get cardPoll => 'Sondage';

  @override
  String get cardTasks => 'Liste de tâches';

  @override
  String get cardQuestion => 'Question';

  @override
  String get cardListTitle => 'Titre de la liste';

  @override
  String cardChoice(int n) {
    return 'Choix $n';
  }

  @override
  String cardTask(int n) {
    return 'Tâche $n';
  }

  @override
  String get cardAddChoice => 'Ajouter un choix';

  @override
  String get cardAddTask => 'Ajouter une tâche';

  @override
  String get cardSeveral => 'Plusieurs réponses';

  @override
  String get cardOneAnswer => 'Une seule réponse';

  @override
  String get cardNeeds =>
      'Écrivez une question et au moins deux choix différents.';

  @override
  String get cardNeedsTask => 'Écrivez un titre et au moins une tâche.';

  @override
  String get cardClosed => 'Clos';

  @override
  String get cardClose => 'Clore';

  @override
  String get cardHistory => 'Historique';

  @override
  String get cardNoHistory => 'Rien pour le moment.';

  @override
  String cardVoters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count votants',
      one: '1 votant',
      zero: 'Aucun vote',
    );
    return '$_temp0';
  }

  @override
  String cardDone(int done, int all) {
    return '$done sur $all faites';
  }

  @override
  String get cardYou => 'Vous';

  @override
  String cardVoted(String who, String what) {
    return '$who : a voté $what';
  }

  @override
  String cardUnvoted(String who) {
    return '$who : a retiré son vote';
  }

  @override
  String cardTicked(String who, String what) {
    return '$who : a coché $what';
  }

  @override
  String cardUnticked(String who, String what) {
    return '$who : a décoché $what';
  }

  @override
  String cardShut(String who) {
    return '$who : a clos';
  }

  @override
  String get cardChoices => 'Choix';

  @override
  String get cardTasksHead => 'Tâches';

  @override
  String get cardAskHint => 'Posez votre question';

  @override
  String get cardListHint => 'Par exemple : À apporter';

  @override
  String get capsuleTile => 'Capsule';

  @override
  String get capsuleTitle => 'Capsule temporelle';

  @override
  String get capsuleMessage => 'Message';

  @override
  String get capsuleHint => 'Écrivez ce qui s’ouvrira plus tard';

  @override
  String get capsuleFile => 'Ajouter une photo, une vidéo ou un fichier';

  @override
  String get capsuleWhen => 'Ouverture';

  @override
  String get capsuleSeal => 'Sceller et envoyer';

  @override
  String get capsuleEmpty => 'Écrivez un message ou ajoutez un fichier.';

  @override
  String get capsuleFuture => 'Choisissez une date à venir.';

  @override
  String capsuleLocked(String date, String time) {
    return 'S’ouvrira le $date à $time';
  }

  @override
  String capsuleLeft(String left) {
    return 'Dans $left';
  }

  @override
  String capsuleDays(int d, int h) {
    return '$d j $h h';
  }

  @override
  String capsuleHours(int h, int m) {
    return '$h h $m min';
  }

  @override
  String capsuleMinutes(int m) {
    return '$m min';
  }

  @override
  String get capsuleOpen => 'Ouvrir';

  @override
  String get capsuleCancel => 'Annuler la capsule';

  @override
  String get capsuleGone => 'Capsule annulée ou indisponible';

  @override
  String get capsuleOpened => 'Capsule ouverte';

  @override
  String get capsuleReady => 'Prête à être ouverte';

  @override
  String get walletsTitle => 'Portefeuille du groupe';

  @override
  String get walletNone =>
      'Aucun portefeuille. Créez-en un pour suivre les contributions et les dépenses du groupe.';

  @override
  String get walletNew => 'Nouveau portefeuille';

  @override
  String get walletCreate => 'Créer';

  @override
  String get walletTitleHint => 'Titre (voyage, caisse, cadeau…)';

  @override
  String get walletNeedsTitle => 'Donnez un titre.';

  @override
  String get walletDescriptionHint => 'Description (facultative)';

  @override
  String get walletCurrency => 'Devise';

  @override
  String get walletGoalHint => 'Objectif (facultatif)';

  @override
  String get walletDeadlineHint => 'Date limite (facultative)';

  @override
  String get walletBadAmount => 'Montant invalide.';

  @override
  String get walletBalance => 'Solde';

  @override
  String get walletClosed => 'Clos';

  @override
  String get walletConfirmed => 'Encaissé';

  @override
  String get walletSpent => 'Dépensé';

  @override
  String get walletPending => 'En attente';

  @override
  String get walletRejected => 'Refusée';

  @override
  String get walletWithdrawn => 'Retirée';

  @override
  String walletGoalOf(String sum) {
    return 'Objectif : $sum';
  }

  @override
  String walletUntil(String date) {
    return 'Jusqu’au $date';
  }

  @override
  String get walletNoFunds =>
      'GudVib suit les contributions et dépenses ; la plateforme ne détient pas les fonds dans cette version.';

  @override
  String get walletContributions => 'Contributions';

  @override
  String get walletExpenses => 'Dépenses';

  @override
  String get walletContribute => 'Contribuer';

  @override
  String get walletExpense => 'Dépense';

  @override
  String get walletDeclare => 'Déclarer';

  @override
  String get walletDeclareHint =>
      'Votre contribution reste en attente tant qu’un responsable ne l’a pas confirmée.';

  @override
  String get walletSave => 'Enregistrer';

  @override
  String walletAmountHint(String currency) {
    return 'Montant en $currency';
  }

  @override
  String get walletNoteHint => 'Note (facultative)';

  @override
  String get walletLabelHint => 'Pour quoi ?';

  @override
  String get walletNeedsLabel => 'Dites à quoi sert la dépense.';

  @override
  String get walletReceiptAdd => 'Joindre le reçu (facultatif)';

  @override
  String get walletReceiptReady => 'Reçu joint';

  @override
  String get walletReceiptHint =>
      'Les membres le voient dans la discussion du groupe.';

  @override
  String walletReceiptCaption(String label) {
    return 'Reçu : $label';
  }

  @override
  String get walletReceiptSee => 'voir le reçu';

  @override
  String get walletReceiptGone => 'Ce reçu n’est pas sur cet appareil.';

  @override
  String get walletConfirm => 'Confirmer la réception';

  @override
  String get walletReject => 'Refuser';

  @override
  String get walletWithdraw => 'Retirer';

  @override
  String get walletVoid => 'Annuler cette dépense';

  @override
  String get walletVoided => 'Annulée';

  @override
  String get walletVoidSure =>
      'Annuler cette dépense ? Elle reste visible, barrée.';

  @override
  String get walletClose => 'Clore le portefeuille';

  @override
  String get walletCloseSure =>
      'Clore ce portefeuille ? Plus rien ne pourra y être ajouté.';

  @override
  String get walletJournal => 'Historique';

  @override
  String get walletDidOpen => 'a créé le portefeuille';

  @override
  String get walletDidDeclare => 'a déclaré une contribution';

  @override
  String get walletDidConfirm => 'a confirmé une contribution';

  @override
  String get walletDidReject => 'a refusé une contribution';

  @override
  String get walletDidWithdraw => 'a retiré sa contribution';

  @override
  String get walletDidSpend => 'a ajouté une dépense';

  @override
  String get walletDidVoid => 'a annulé une dépense';

  @override
  String get walletDidClose => 'a clos le portefeuille';

  @override
  String get statusWaits => 'Votre statut partira dès que le réseau reviendra.';

  @override
  String get unlockTitle => 'Déverrouiller GudVib';

  @override
  String get unlockHint => 'Confirmez votre identité';

  @override
  String get shownOnProfile => 'Visible sur mon profil';

  @override
  String get hiddenFromProfile => 'Masqué sur mon profil';

  @override
  String get scheduleSend => 'Programmer l’envoi';

  @override
  String get scheduleOnce => 'Une seule fois';

  @override
  String get scheduleDaily => 'Chaque jour';

  @override
  String scheduleEvery(int days) {
    return 'Tous les $days jours';
  }

  @override
  String get scheduleRepeating => 'l’envoi répété';

  @override
  String get scheduleInPast => 'Choisissez une heure à venir.';

  @override
  String get scheduleFailed => 'La programmation a échoué. Réessayez.';

  @override
  String scheduledFor(String when) {
    return 'Programmé pour $when';
  }

  @override
  String scheduledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count envois programmés',
      one: '1 envoi programmé',
      zero: 'Aucun envoi programmé',
    );
    return '$_temp0';
  }

  @override
  String get scheduleNotSent => 'Non envoyé';

  @override
  String get attachment => 'Pièce jointe';

  @override
  String get capsuleTomorrow => 'Demain';

  @override
  String get capsuleInWeek => 'Dans 1 semaine';

  @override
  String get capsuleInMonth => 'Dans 1 mois';

  @override
  String get capsuleInYear => 'Dans 1 an';

  @override
  String get scheduleWaiting => 'En attente du réseau';

  @override
  String get scheduleCancelFailed => 'Impossible d’annuler sans réseau.';

  @override
  String get scheduleThreeAtMost => 'Jusqu’à 3 médias pour un envoi programmé.';

  @override
  String get forwardFrequent => 'Contacts fréquents';

  @override
  String get forwardRecent => 'Discussions récentes';

  @override
  String deleteSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimer $count messages ?',
      one: 'Supprimer le message ?',
    );
    return '$_temp0';
  }

  @override
  String get developedBy => 'Développé par JC Multimedia Studio';

  @override
  String get soundCredits =>
      'Sons de l’application : Canonical Ltd. (CC BY-SA 3.0), Mauricio Duarte (CC BY 4.0).';

  @override
  String noticeSummary(int count) {
    return '$count conversations';
  }

  @override
  String emojiModern(int size) {
    return 'Emojis récents ($size Mo)';
  }

  @override
  String get emojiModernGet => 'Télécharger';

  @override
  String get statusSending => 'Envoi en cours…';

  @override
  String get statusPublished => 'Statut publié';

  @override
  String likeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count j’aime',
      one: '1 j’aime',
      zero: 'J’aime',
    );
    return '$_temp0';
  }

  @override
  String get theirInfo => 'Informations';
}
