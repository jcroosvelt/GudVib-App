import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('pt'),
  ];

  /// No description provided for @tabChats.
  ///
  /// In fr, this message translates to:
  /// **'Discussions'**
  String get tabChats;

  /// No description provided for @tabGroups.
  ///
  /// In fr, this message translates to:
  /// **'Groupes'**
  String get tabGroups;

  /// No description provided for @tabStories.
  ///
  /// In fr, this message translates to:
  /// **'Statuts'**
  String get tabStories;

  /// No description provided for @tabCalls.
  ///
  /// In fr, this message translates to:
  /// **'Appels'**
  String get tabCalls;

  /// No description provided for @chatsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune discussion'**
  String get chatsEmptyTitle;

  /// No description provided for @chatsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Touchez le crayon pour écrire à quelqu’un. Vos messages sont chiffrés de bout en bout.'**
  String get chatsEmptyBody;

  /// No description provided for @groupsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun groupe'**
  String get groupsEmptyTitle;

  /// No description provided for @groupsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Créez un groupe avec le bouton en bas. Ses messages sont chiffrés de bout en bout.'**
  String get groupsEmptyBody;

  /// No description provided for @storiesEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun statut'**
  String get storiesEmptyTitle;

  /// No description provided for @storiesEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les statuts de vos contacts et de vos groupes apparaîtront ici pendant 24 heures.'**
  String get storiesEmptyBody;

  /// No description provided for @callsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun appel'**
  String get callsEmptyTitle;

  /// No description provided for @callsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les appels audio et vidéo ne sont pas encore disponibles dans cette version.'**
  String get callsEmptyBody;

  /// No description provided for @menuOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le menu'**
  String get menuOpen;

  /// No description provided for @menuProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get menuProfile;

  /// No description provided for @menuSettings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get menuSettings;

  /// No description provided for @menuPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité'**
  String get menuPrivacy;

  /// No description provided for @menuSecurity.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité'**
  String get menuSecurity;

  /// No description provided for @menuDevices.
  ///
  /// In fr, this message translates to:
  /// **'Appareils connectés'**
  String get menuDevices;

  /// No description provided for @menuNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get menuNotifications;

  /// No description provided for @menuStorage.
  ///
  /// In fr, this message translates to:
  /// **'Stockage'**
  String get menuStorage;

  /// No description provided for @menuHelp.
  ///
  /// In fr, this message translates to:
  /// **'Aide & Support'**
  String get menuHelp;

  /// No description provided for @menuReport.
  ///
  /// In fr, this message translates to:
  /// **'Signalement'**
  String get menuReport;

  /// No description provided for @menuAbout.
  ///
  /// In fr, this message translates to:
  /// **'À propos de GudVib'**
  String get menuAbout;

  /// No description provided for @menuSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get menuSignOut;

  /// No description provided for @comingSoon.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt disponible'**
  String get comingSoon;

  /// No description provided for @tagline.
  ///
  /// In fr, this message translates to:
  /// **'Bonnes vibes, bonnes discussions.'**
  String get tagline;

  /// No description provided for @aboutVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version de l\'application'**
  String get aboutVersion;

  /// No description provided for @aboutServer.
  ///
  /// In fr, this message translates to:
  /// **'État du service'**
  String get aboutServer;

  /// No description provided for @serverChecking.
  ///
  /// In fr, this message translates to:
  /// **'Vérification en cours…'**
  String get serverChecking;

  /// No description provided for @serverOk.
  ///
  /// In fr, this message translates to:
  /// **'Connecté. Votre version est à jour.'**
  String get serverOk;

  /// No description provided for @serverUpdateAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Connecté. Une mise à jour est disponible.'**
  String get serverUpdateAvailable;

  /// No description provided for @serverUpdateRequired.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour obligatoire : cette version n\'est plus prise en charge.'**
  String get serverUpdateRequired;

  /// No description provided for @serverNotConfigured.
  ///
  /// In fr, this message translates to:
  /// **'Cette version de GudVib ne peut pas se connecter.'**
  String get serverNotConfigured;

  /// No description provided for @serverOffline.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de se connecter. Vérifiez votre connexion Internet.'**
  String get serverOffline;

  /// No description provided for @serverError.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Réessayez.'**
  String get serverError;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @licenses.
  ///
  /// In fr, this message translates to:
  /// **'Licences open source'**
  String get licenses;

  /// No description provided for @notFoundTitle.
  ///
  /// In fr, this message translates to:
  /// **'Page introuvable'**
  String get notFoundTitle;

  /// No description provided for @backHome.
  ///
  /// In fr, this message translates to:
  /// **'Retour à l\'accueil'**
  String get backHome;

  /// No description provided for @demoBanner.
  ///
  /// In fr, this message translates to:
  /// **'Mode démo : contenu fictif, rien n’est envoyé'**
  String get demoBanner;

  /// No description provided for @myStatus.
  ///
  /// In fr, this message translates to:
  /// **'Mon statut'**
  String get myStatus;

  /// No description provided for @searchChats.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une discussion…'**
  String get searchChats;

  /// No description provided for @online.
  ///
  /// In fr, this message translates to:
  /// **'En ligne'**
  String get online;

  /// No description provided for @videoCall.
  ///
  /// In fr, this message translates to:
  /// **'Appel vidéo'**
  String get videoCall;

  /// No description provided for @audioCall.
  ///
  /// In fr, this message translates to:
  /// **'Appel vocal'**
  String get audioCall;

  /// No description provided for @writeMessage.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un message…'**
  String get writeMessage;

  /// No description provided for @attach.
  ///
  /// In fr, this message translates to:
  /// **'Joindre un fichier'**
  String get attach;

  /// No description provided for @send.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get send;

  /// No description provided for @createGroup.
  ///
  /// In fr, this message translates to:
  /// **'Créer un groupe'**
  String get createGroup;

  /// No description provided for @createGroupHint.
  ///
  /// In fr, this message translates to:
  /// **'Rassemblez vos proches'**
  String get createGroupHint;

  /// No description provided for @yourGroups.
  ///
  /// In fr, this message translates to:
  /// **'Vos groupes'**
  String get yourGroups;

  /// No description provided for @stayConnected.
  ///
  /// In fr, this message translates to:
  /// **'Restez connecté'**
  String get stayConnected;

  /// No description provided for @stayConnectedBody.
  ///
  /// In fr, this message translates to:
  /// **'Appelez vos amis et votre famille gratuitement'**
  String get stayConnectedBody;

  /// No description provided for @newCall.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel appel'**
  String get newCall;

  /// No description provided for @recentCalls.
  ///
  /// In fr, this message translates to:
  /// **'Appels récents'**
  String get recentCalls;

  /// No description provided for @followers.
  ///
  /// In fr, this message translates to:
  /// **'Abonnés'**
  String get followers;

  /// No description provided for @following.
  ///
  /// In fr, this message translates to:
  /// **'Abonnements'**
  String get following;

  /// No description provided for @friends.
  ///
  /// In fr, this message translates to:
  /// **'Amis'**
  String get friends;

  /// No description provided for @editProfile.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le profil'**
  String get editProfile;

  /// No description provided for @memberSince.
  ///
  /// In fr, this message translates to:
  /// **'Membre depuis le 1 janv. 2026'**
  String get memberSince;

  /// No description provided for @account.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get account;

  /// No description provided for @appearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get appearance;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @manageProfile.
  ///
  /// In fr, this message translates to:
  /// **'Gérer vos informations'**
  String get manageProfile;

  /// No description provided for @premium.
  ///
  /// In fr, this message translates to:
  /// **'GudVib Premium'**
  String get premium;

  /// No description provided for @premiumHint.
  ///
  /// In fr, this message translates to:
  /// **'Plus de possibilités'**
  String get premiumHint;

  /// No description provided for @memberCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} membres'**
  String memberCount(int count);

  /// No description provided for @continueWithGoogle.
  ///
  /// In fr, this message translates to:
  /// **'Continuer avec Google'**
  String get continueWithGoogle;

  /// No description provided for @noPhoneNumber.
  ///
  /// In fr, this message translates to:
  /// **'Aucun numéro de téléphone demandé.'**
  String get noPhoneNumber;

  /// No description provided for @signInNotConfigured.
  ///
  /// In fr, this message translates to:
  /// **'La connexion n’est pas disponible pour le moment.'**
  String get signInNotConfigured;

  /// No description provided for @signInFailed.
  ///
  /// In fr, this message translates to:
  /// **'La connexion a échoué. Réessayez.'**
  String get signInFailed;

  /// No description provided for @usernameTitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un pseudo'**
  String get usernameTitle;

  /// No description provided for @usernameIntro.
  ///
  /// In fr, this message translates to:
  /// **'Les autres vous trouveront avec ce pseudo, sans numéro de téléphone.'**
  String get usernameIntro;

  /// No description provided for @usernameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo'**
  String get usernameLabel;

  /// No description provided for @displayNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom affiché'**
  String get displayNameLabel;

  /// No description provided for @usernameRules.
  ///
  /// In fr, this message translates to:
  /// **'3 à 30 caractères : lettres sans accent, chiffres, « _ » et « . ». Commence par une lettre.'**
  String get usernameRules;

  /// No description provided for @usernameAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Ce pseudo est disponible.'**
  String get usernameAvailable;

  /// No description provided for @usernameTaken.
  ///
  /// In fr, this message translates to:
  /// **'Ce pseudo est déjà pris.'**
  String get usernameTaken;

  /// No description provided for @usernameReserved.
  ///
  /// In fr, this message translates to:
  /// **'Ce pseudo est réservé.'**
  String get usernameReserved;

  /// No description provided for @usernameInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo non valide : 3 à 30 lettres sans accent, chiffres, « _ » ou « . », en commençant par une lettre.'**
  String get usernameInvalid;

  /// No description provided for @continueLabel.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueLabel;

  /// No description provided for @newMessage.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau message'**
  String get newMessage;

  /// No description provided for @searchPeople.
  ///
  /// In fr, this message translates to:
  /// **'Nom, pseudo, e-mail ou numéro'**
  String get searchPeople;

  /// No description provided for @newGroup.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau groupe'**
  String get newGroup;

  /// No description provided for @addContact.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter par pseudo'**
  String get addContact;

  /// No description provided for @yourContacts.
  ///
  /// In fr, this message translates to:
  /// **'Vos contacts'**
  String get yourContacts;

  /// No description provided for @nobodyFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun contact trouvé.'**
  String get nobodyFound;

  /// No description provided for @search.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get search;

  /// No description provided for @camera.
  ///
  /// In fr, this message translates to:
  /// **'Appareil photo'**
  String get camera;

  /// No description provided for @emoji.
  ///
  /// In fr, this message translates to:
  /// **'Émoticônes'**
  String get emoji;

  /// No description provided for @seeAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout voir'**
  String get seeAll;

  /// No description provided for @media.
  ///
  /// In fr, this message translates to:
  /// **'Médias'**
  String get media;

  /// No description provided for @about.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get about;

  /// No description provided for @noMedia.
  ///
  /// In fr, this message translates to:
  /// **'Aucun média'**
  String get noMedia;

  /// No description provided for @changePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Changer la photo'**
  String get changePhoto;

  /// No description provided for @more.
  ///
  /// In fr, this message translates to:
  /// **'Plus d’options'**
  String get more;

  /// No description provided for @pinned.
  ///
  /// In fr, this message translates to:
  /// **'Épinglé'**
  String get pinned;

  /// No description provided for @errorTooSoon.
  ///
  /// In fr, this message translates to:
  /// **'Trop tôt : réessayez plus tard.'**
  String get errorTooSoon;

  /// No description provided for @usernameChangeRule.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez changer de pseudo une fois tous les 30 jours.'**
  String get usernameChangeRule;

  /// No description provided for @bio.
  ///
  /// In fr, this message translates to:
  /// **'Biographie'**
  String get bio;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré'**
  String get saved;

  /// No description provided for @privacyDiscoverable.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut me trouver'**
  String get privacyDiscoverable;

  /// No description provided for @privacyInvitable.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut m’inviter'**
  String get privacyInvitable;

  /// No description provided for @privacyAvatar.
  ///
  /// In fr, this message translates to:
  /// **'Qui voit ma photo'**
  String get privacyAvatar;

  /// No description provided for @privacyBio.
  ///
  /// In fr, this message translates to:
  /// **'Qui voit ma biographie'**
  String get privacyBio;

  /// No description provided for @privacyPresence.
  ///
  /// In fr, this message translates to:
  /// **'Qui voit ma présence'**
  String get privacyPresence;

  /// No description provided for @privacyStories.
  ///
  /// In fr, this message translates to:
  /// **'Qui voit mes statuts'**
  String get privacyStories;

  /// No description provided for @privacyReadReceipts.
  ///
  /// In fr, this message translates to:
  /// **'Accusés de lecture'**
  String get privacyReadReceipts;

  /// No description provided for @privacyTyping.
  ///
  /// In fr, this message translates to:
  /// **'Indicateur de saisie'**
  String get privacyTyping;

  /// No description provided for @audienceEveryone.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde'**
  String get audienceEveryone;

  /// No description provided for @audienceContacts.
  ///
  /// In fr, this message translates to:
  /// **'Contacts'**
  String get audienceContacts;

  /// No description provided for @audienceNobody.
  ///
  /// In fr, this message translates to:
  /// **'Personne'**
  String get audienceNobody;

  /// No description provided for @blockedAccounts.
  ///
  /// In fr, this message translates to:
  /// **'Comptes bloqués'**
  String get blockedAccounts;

  /// No description provided for @noBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte bloqué'**
  String get noBlocked;

  /// No description provided for @block.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In fr, this message translates to:
  /// **'Débloquer'**
  String get unblock;

  /// No description provided for @searchMinimum.
  ///
  /// In fr, this message translates to:
  /// **'Au moins 3 caractères'**
  String get searchMinimum;

  /// No description provided for @blockedDone.
  ///
  /// In fr, this message translates to:
  /// **'@{username} est bloqué'**
  String blockedDone(String username);

  /// No description provided for @displayNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un nom.'**
  String get displayNameRequired;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @disconnect.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecter'**
  String get disconnect;

  /// No description provided for @disconnectQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecter cet appareil ? Il devra se reconnecter.'**
  String get disconnectQuestion;

  /// No description provided for @disconnectOthers.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecter les autres appareils'**
  String get disconnectOthers;

  /// No description provided for @disconnectOthersQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecter tous les autres appareils ?'**
  String get disconnectOthersQuestion;

  /// No description provided for @thisDevice.
  ///
  /// In fr, this message translates to:
  /// **'Cet appareil'**
  String get thisDevice;

  /// No description provided for @recentActivity.
  ///
  /// In fr, this message translates to:
  /// **'Activité récente'**
  String get recentActivity;

  /// No description provided for @eventSignedIn.
  ///
  /// In fr, this message translates to:
  /// **'Connexion au compte'**
  String get eventSignedIn;

  /// No description provided for @eventReused.
  ///
  /// In fr, this message translates to:
  /// **'Session fermée par sécurité'**
  String get eventReused;

  /// No description provided for @eventDeviceAdded.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel appareil ajouté'**
  String get eventDeviceAdded;

  /// No description provided for @eventDeviceRevoked.
  ///
  /// In fr, this message translates to:
  /// **'Appareil déconnecté'**
  String get eventDeviceRevoked;

  /// No description provided for @lastActive.
  ///
  /// In fr, this message translates to:
  /// **'Dernière activité : {date}'**
  String lastActive(String date);

  /// No description provided for @write.
  ///
  /// In fr, this message translates to:
  /// **'Écrire'**
  String get write;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @peerNotReady.
  ///
  /// In fr, this message translates to:
  /// **'Cette personne ne peut pas encore recevoir de messages.'**
  String get peerNotReady;

  /// No description provided for @messageNotSent.
  ///
  /// In fr, this message translates to:
  /// **'Message non envoyé. Réessayez.'**
  String get messageNotSent;

  /// No description provided for @safetyNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de sécurité'**
  String get safetyNumber;

  /// No description provided for @safetyNumberHelp.
  ///
  /// In fr, this message translates to:
  /// **'Comparez ces chiffres avec ceux de votre correspondant, de vive voix. S’ils sont identiques, personne ne s’est interposé entre vous.'**
  String get safetyNumberHelp;

  /// No description provided for @safetyNumberLater.
  ///
  /// In fr, this message translates to:
  /// **'Il sera disponible après le premier message.'**
  String get safetyNumberLater;

  /// No description provided for @encryptionUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'L’envoi de messages n’est pas disponible sur cet appareil.'**
  String get encryptionUnavailable;

  /// No description provided for @encryptionNotice.
  ///
  /// In fr, this message translates to:
  /// **'Seuls vous et {name} pouvez lire ces messages. Même GudVib ne le peut pas.'**
  String encryptionNotice(String name);

  /// No description provided for @learnMore.
  ///
  /// In fr, this message translates to:
  /// **'En savoir plus'**
  String get learnMore;

  /// No description provided for @encryptionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chiffrement de bout en bout'**
  String get encryptionTitle;

  /// No description provided for @encryptionWhatTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qu’est-ce que cela veut dire ?'**
  String get encryptionWhatTitle;

  /// No description provided for @encryptionWhat.
  ///
  /// In fr, this message translates to:
  /// **'Seuls vous et {name} pouvez lire vos messages.'**
  String encryptionWhat(String name);

  /// No description provided for @encryptionServerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Et GudVib ?'**
  String get encryptionServerTitle;

  /// No description provided for @encryptionServer.
  ///
  /// In fr, this message translates to:
  /// **'GudVib ne peut pas les lire, mais sait qui écrit à qui, et quand.'**
  String get encryptionServer;

  /// No description provided for @encryptionCheckTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get encryptionCheckTitle;

  /// No description provided for @encryptionCheck.
  ///
  /// In fr, this message translates to:
  /// **'Comparez le numéro de sécurité (touchez le nom en haut) avec votre correspondant : s’il est identique, personne ne s’est glissé entre vous.'**
  String get encryptionCheck;

  /// No description provided for @encryptionLimitsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ce que cela ne protège pas'**
  String get encryptionLimitsTitle;

  /// No description provided for @encryptionLimits.
  ///
  /// In fr, this message translates to:
  /// **'{name} peut copier ou partager vos messages. Toute personne qui ouvre votre téléphone peut les lire. La version web protège moins bien que l’application.'**
  String encryptionLimits(String name);

  /// No description provided for @timerOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivés'**
  String get timerOff;

  /// No description provided for @timerDay.
  ///
  /// In fr, this message translates to:
  /// **'24 heures'**
  String get timerDay;

  /// No description provided for @timerWeek.
  ///
  /// In fr, this message translates to:
  /// **'7 jours'**
  String get timerWeek;

  /// No description provided for @timerQuarter.
  ///
  /// In fr, this message translates to:
  /// **'90 jours'**
  String get timerQuarter;

  /// No description provided for @me.
  ///
  /// In fr, this message translates to:
  /// **'Moi'**
  String get me;

  /// No description provided for @copy.
  ///
  /// In fr, this message translates to:
  /// **'Copier'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In fr, this message translates to:
  /// **'Copié'**
  String get copied;

  /// No description provided for @exportChat.
  ///
  /// In fr, this message translates to:
  /// **'Exporter la discussion'**
  String get exportChat;

  /// No description provided for @exportWarning.
  ///
  /// In fr, this message translates to:
  /// **'La discussion sera copiée en texte non chiffré. Toute application qui lit le presse-papiers pourra la voir.'**
  String get exportWarning;

  /// No description provided for @reply.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get reply;

  /// No description provided for @addFavorite.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter aux favoris'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In fr, this message translates to:
  /// **'Retirer des favoris'**
  String get removeFavorite;

  /// No description provided for @pin.
  ///
  /// In fr, this message translates to:
  /// **'Code à 4 chiffres'**
  String get pin;

  /// No description provided for @unpin.
  ///
  /// In fr, this message translates to:
  /// **'Désépingler'**
  String get unpin;

  /// No description provided for @deleteForMe.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer pour moi'**
  String get deleteForMe;

  /// No description provided for @blockQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer @{username} ? Plus aucun message ne passera entre vous.'**
  String blockQuestion(String username);

  /// No description provided for @disappearing.
  ///
  /// In fr, this message translates to:
  /// **'Messages éphémères'**
  String get disappearing;

  /// No description provided for @chatTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème de la discussion'**
  String get chatTheme;

  /// No description provided for @color.
  ///
  /// In fr, this message translates to:
  /// **'Couleur'**
  String get color;

  /// No description provided for @pinChat.
  ///
  /// In fr, this message translates to:
  /// **'Épingler la discussion'**
  String get pinChat;

  /// No description provided for @unpinChat.
  ///
  /// In fr, this message translates to:
  /// **'Désépingler la discussion'**
  String get unpinChat;

  /// No description provided for @clearChat.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la discussion'**
  String get clearChat;

  /// No description provided for @clearChatQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Effacer tous les messages sur cet appareil ? Votre correspondant garde les siens.'**
  String get clearChatQuestion;

  /// No description provided for @messageUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Message indisponible'**
  String get messageUnavailable;

  /// No description provided for @favorites.
  ///
  /// In fr, this message translates to:
  /// **'Favoris'**
  String get favorites;

  /// No description provided for @noFavorites.
  ///
  /// In fr, this message translates to:
  /// **'Aucun favori'**
  String get noFavorites;

  /// No description provided for @noFavoritesBody.
  ///
  /// In fr, this message translates to:
  /// **'Appuyez longuement sur une discussion ou un message pour l’ajouter.'**
  String get noFavoritesBody;

  /// No description provided for @storageHint.
  ///
  /// In fr, this message translates to:
  /// **'Messages conservés sur cet appareil.'**
  String get storageHint;

  /// No description provided for @systemLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue du système'**
  String get systemLanguage;

  /// No description provided for @voiceMessage.
  ///
  /// In fr, this message translates to:
  /// **'Message vocal'**
  String get voiceMessage;

  /// No description provided for @recording.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement'**
  String get recording;

  /// No description provided for @microphoneRefused.
  ///
  /// In fr, this message translates to:
  /// **'Micro indisponible : autorisez-le pour enregistrer.'**
  String get microphoneRefused;

  /// No description provided for @play.
  ///
  /// In fr, this message translates to:
  /// **'Écouter'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @appLock.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage de l’application'**
  String get appLock;

  /// No description provided for @pinAgain.
  ///
  /// In fr, this message translates to:
  /// **'Encore une fois'**
  String get pinAgain;

  /// No description provided for @choosePin.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un code'**
  String get choosePin;

  /// No description provided for @pinTooShort.
  ///
  /// In fr, this message translates to:
  /// **'Il faut 4 chiffres.'**
  String get pinTooShort;

  /// No description provided for @pinDifferent.
  ///
  /// In fr, this message translates to:
  /// **'Les deux codes diffèrent.'**
  String get pinDifferent;

  /// No description provided for @pinWrong.
  ///
  /// In fr, this message translates to:
  /// **'Code incorrect.'**
  String get pinWrong;

  /// No description provided for @pinWait.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais : attendez 30 secondes.'**
  String get pinWait;

  /// No description provided for @unlock.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller'**
  String get unlock;

  /// No description provided for @changePin.
  ///
  /// In fr, this message translates to:
  /// **'Changer le code'**
  String get changePin;

  /// No description provided for @removeLock.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le verrouillage'**
  String get removeLock;

  /// No description provided for @forgotPin.
  ///
  /// In fr, this message translates to:
  /// **'Code oublié ?'**
  String get forgotPin;

  /// No description provided for @biometricFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’empreinte n’a pas ouvert l’application. Entrez le code, ou touchez « Code oublié ? ».'**
  String get biometricFailed;

  /// No description provided for @forgotPinProve.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouillez votre téléphone pour choisir un nouveau code'**
  String get forgotPinProve;

  /// No description provided for @forgotPinNoScreenLock.
  ///
  /// In fr, this message translates to:
  /// **'Pour choisir un nouveau code sans rien perdre, activez d’abord le verrouillage d’écran de votre téléphone (code ou schéma), puis revenez ici.'**
  String get forgotPinNoScreenLock;

  /// No description provided for @lockChat.
  ///
  /// In fr, this message translates to:
  /// **'Verrouiller la discussion'**
  String get lockChat;

  /// No description provided for @unlockChat.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le verrou'**
  String get unlockChat;

  /// No description provided for @lockedChat.
  ///
  /// In fr, this message translates to:
  /// **'Discussion verrouillée'**
  String get lockedChat;

  /// No description provided for @biometric.
  ///
  /// In fr, this message translates to:
  /// **'Empreinte ou Face ID'**
  String get biometric;

  /// No description provided for @twoFactor.
  ///
  /// In fr, this message translates to:
  /// **'Vérification en deux étapes'**
  String get twoFactor;

  /// No description provided for @twoFactorWhy.
  ///
  /// In fr, this message translates to:
  /// **'Ce code vous sera demandé si vous changez de téléphone ou réinstallez l’application.'**
  String get twoFactorWhy;

  /// No description provided for @twoFactorEnter.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code de vérification de votre compte.'**
  String get twoFactorEnter;

  /// No description provided for @pinLockedServer.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais. Réessayez plus tard.'**
  String get pinLockedServer;

  /// No description provided for @pinResetPending.
  ///
  /// In fr, this message translates to:
  /// **'Code oublié : il sera retiré 7 jours après votre demande, si aucun de vos appareils ne se connecte d’ici là. Revenez alors.'**
  String get pinResetPending;

  /// No description provided for @currentPin.
  ///
  /// In fr, this message translates to:
  /// **'Code actuel'**
  String get currentPin;

  /// No description provided for @newPin.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau code'**
  String get newPin;

  /// No description provided for @privacySecurity.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité et sécurité'**
  String get privacySecurity;

  /// No description provided for @dataStorage.
  ///
  /// In fr, this message translates to:
  /// **'Données et stockage'**
  String get dataStorage;

  /// No description provided for @accessibility.
  ///
  /// In fr, this message translates to:
  /// **'Accessibilité'**
  String get accessibility;

  /// No description provided for @invite.
  ///
  /// In fr, this message translates to:
  /// **'Inviter une personne'**
  String get invite;

  /// No description provided for @inviteText.
  ///
  /// In fr, this message translates to:
  /// **'Rejoins-moi sur GudVib : mon pseudo est @{name}.'**
  String inviteText(String name);

  /// No description provided for @nightMode.
  ///
  /// In fr, this message translates to:
  /// **'Mode de nuit'**
  String get nightMode;

  /// No description provided for @modeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Comme le téléphone'**
  String get modeSystem;

  /// No description provided for @modeLight.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get modeLight;

  /// No description provided for @modeDark.
  ///
  /// In fr, this message translates to:
  /// **'Toujours'**
  String get modeDark;

  /// No description provided for @messageSize.
  ///
  /// In fr, this message translates to:
  /// **'Taille du texte des messages'**
  String get messageSize;

  /// No description provided for @messageSample.
  ///
  /// In fr, this message translates to:
  /// **'Voici la taille de vos messages.'**
  String get messageSample;

  /// No description provided for @messageColor.
  ///
  /// In fr, this message translates to:
  /// **'Couleur du texte des messages reçus'**
  String get messageColor;

  /// No description provided for @enterSends.
  ///
  /// In fr, this message translates to:
  /// **'La touche Entrée envoie'**
  String get enterSends;

  /// No description provided for @boldText.
  ///
  /// In fr, this message translates to:
  /// **'Texte en gras'**
  String get boldText;

  /// No description provided for @reduceMotion.
  ///
  /// In fr, this message translates to:
  /// **'Réduire les animations'**
  String get reduceMotion;

  /// No description provided for @privacyHint.
  ///
  /// In fr, this message translates to:
  /// **'Photo, bio, présence, groupes, comptes bloqués'**
  String get privacyHint;

  /// No description provided for @editMessage.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get editMessage;

  /// No description provided for @deleteForAll.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer pour tout le monde'**
  String get deleteForAll;

  /// No description provided for @messageDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Message supprimé'**
  String get messageDeleted;

  /// No description provided for @edited.
  ///
  /// In fr, this message translates to:
  /// **'modifié'**
  String get edited;

  /// No description provided for @editing.
  ///
  /// In fr, this message translates to:
  /// **'Modification du message'**
  String get editing;

  /// No description provided for @pinMessage.
  ///
  /// In fr, this message translates to:
  /// **'Épingler'**
  String get pinMessage;

  /// No description provided for @typingNow.
  ///
  /// In fr, this message translates to:
  /// **'en train d’écrire…'**
  String get typingNow;

  /// No description provided for @groupName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du groupe'**
  String get groupName;

  /// No description provided for @groupInfo.
  ///
  /// In fr, this message translates to:
  /// **'Infos du groupe'**
  String get groupInfo;

  /// No description provided for @renameGroup.
  ///
  /// In fr, this message translates to:
  /// **'Renommer le groupe'**
  String get renameGroup;

  /// No description provided for @addMember.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un membre'**
  String get addMember;

  /// No description provided for @removeMember.
  ///
  /// In fr, this message translates to:
  /// **'Retirer du groupe'**
  String get removeMember;

  /// No description provided for @removeMemberQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Retirer {name} du groupe ?'**
  String removeMemberQuestion(String name);

  /// No description provided for @makeAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Nommer administrateur'**
  String get makeAdmin;

  /// No description provided for @removeAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le rôle d’administrateur'**
  String get removeAdmin;

  /// No description provided for @roleOwner.
  ///
  /// In fr, this message translates to:
  /// **'Propriétaire'**
  String get roleOwner;

  /// No description provided for @roleAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Administrateur'**
  String get roleAdmin;

  /// No description provided for @leaveGroup.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le groupe'**
  String get leaveGroup;

  /// No description provided for @leaveGroupQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne recevrez plus les messages de ce groupe.'**
  String get leaveGroupQuestion;

  /// No description provided for @notAMember.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne faites plus partie de ce groupe.'**
  String get notAMember;

  /// No description provided for @groupInvitationFrom.
  ///
  /// In fr, this message translates to:
  /// **'{name} vous invite dans un groupe'**
  String groupInvitationFrom(String name);

  /// No description provided for @acceptInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get acceptInvitation;

  /// No description provided for @declineInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get declineInvitation;

  /// No description provided for @invitationPending.
  ///
  /// In fr, this message translates to:
  /// **'Invitation envoyée'**
  String get invitationPending;

  /// No description provided for @cancelInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l’invitation'**
  String get cancelInvitation;

  /// No description provided for @groupEncryptionNotice.
  ///
  /// In fr, this message translates to:
  /// **'Seuls les membres de ce groupe peuvent lire ces messages. Même GudVib ne le peut pas.'**
  String get groupEncryptionNotice;

  /// No description provided for @groupEncryptionWhat.
  ///
  /// In fr, this message translates to:
  /// **'Chaque message est verrouillé sur votre appareil avant de partir. Seuls les appareils des membres du groupe peuvent le déverrouiller.'**
  String get groupEncryptionWhat;

  /// No description provided for @groupEncryptionLimits.
  ///
  /// In fr, this message translates to:
  /// **'Les membres du groupe peuvent copier ou partager vos messages. Toute personne qui ouvre votre téléphone peut les lire. La version web protège moins bien que l’application.'**
  String get groupEncryptionLimits;

  /// No description provided for @addMembers.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des membres'**
  String get addMembers;

  /// No description provided for @nameTheGroup.
  ///
  /// In fr, this message translates to:
  /// **'Donner un nom au groupe'**
  String get nameTheGroup;

  /// No description provided for @selectedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 personne choisie} other{{count} personnes choisies}}'**
  String selectedCount(int count);

  /// No description provided for @searchResults.
  ///
  /// In fr, this message translates to:
  /// **'Autres résultats'**
  String get searchResults;

  /// No description provided for @searchUsername.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un pseudo'**
  String get searchUsername;

  /// No description provided for @next.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get next;

  /// No description provided for @groupEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Messages chiffrés de bout en bout'**
  String get groupEncrypted;

  /// No description provided for @quickAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get quickAdd;

  /// No description provided for @quickPin.
  ///
  /// In fr, this message translates to:
  /// **'Épingler'**
  String get quickPin;

  /// No description provided for @quickUnpin.
  ///
  /// In fr, this message translates to:
  /// **'Désépingler'**
  String get quickUnpin;

  /// No description provided for @quickFavorite.
  ///
  /// In fr, this message translates to:
  /// **'Favori'**
  String get quickFavorite;

  /// No description provided for @quickLock.
  ///
  /// In fr, this message translates to:
  /// **'Verrouiller'**
  String get quickLock;

  /// No description provided for @quickUnlock.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get quickUnlock;

  /// No description provided for @members.
  ///
  /// In fr, this message translates to:
  /// **'Membres'**
  String get members;

  /// No description provided for @groupPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo du groupe'**
  String get groupPhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une photo'**
  String get choosePhoto;

  /// No description provided for @removePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la photo'**
  String get removePhoto;

  /// No description provided for @photoUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Cette photo ne peut pas être lue.'**
  String get photoUnreadable;

  /// No description provided for @membersCan.
  ///
  /// In fr, this message translates to:
  /// **'Les membres peuvent'**
  String get membersCan;

  /// No description provided for @settingSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer des messages'**
  String get settingSend;

  /// No description provided for @settingAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des membres'**
  String get settingAdd;

  /// No description provided for @adminsOnly.
  ///
  /// In fr, this message translates to:
  /// **'Seuls les administrateurs peuvent écrire dans ce groupe.'**
  String get adminsOnly;

  /// No description provided for @whoAddsMe.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut m’ajouter à un groupe'**
  String get whoAddsMe;

  /// No description provided for @addedDirectly.
  ///
  /// In fr, this message translates to:
  /// **'On vous ajoute directement.'**
  String get addedDirectly;

  /// No description provided for @addedByInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevez une invitation à accepter ou refuser.'**
  String get addedByInvitation;

  /// No description provided for @addedNever.
  ///
  /// In fr, this message translates to:
  /// **'Ni ajout ni invitation.'**
  String get addedNever;

  /// No description provided for @groupReadReceipts.
  ///
  /// In fr, this message translates to:
  /// **'Accusés de lecture dans les groupes'**
  String get groupReadReceipts;

  /// No description provided for @groupTyping.
  ///
  /// In fr, this message translates to:
  /// **'Indicateur de saisie dans les groupes'**
  String get groupTyping;

  /// No description provided for @needsGeneralSetting.
  ///
  /// In fr, this message translates to:
  /// **'Activez d’abord le réglage général ci-dessus.'**
  String get needsGeneralSetting;

  /// No description provided for @keepVoices.
  ///
  /// In fr, this message translates to:
  /// **'Conserver les messages vocaux'**
  String get keepVoices;

  /// No description provided for @keepVoicesHint.
  ///
  /// In fr, this message translates to:
  /// **'Passé ce délai, le son est effacé de cet appareil. Les favoris sont gardés.'**
  String get keepVoicesHint;

  /// No description provided for @keepAlways.
  ///
  /// In fr, this message translates to:
  /// **'Toujours'**
  String get keepAlways;

  /// No description provided for @keepDays.
  ///
  /// In fr, this message translates to:
  /// **'{days} jours'**
  String keepDays(int days);

  /// No description provided for @removeVoices.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer les messages vocaux'**
  String get removeVoices;

  /// No description provided for @removeVoicesHint.
  ///
  /// In fr, this message translates to:
  /// **'Le texte et les favoris sont gardés.'**
  String get removeVoicesHint;

  /// No description provided for @voiceNotes.
  ///
  /// In fr, this message translates to:
  /// **'Vocaux'**
  String get voiceNotes;

  /// No description provided for @textMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get textMessages;

  /// No description provided for @seenBy.
  ///
  /// In fr, this message translates to:
  /// **'Vu par {count}'**
  String seenBy(int count);

  /// No description provided for @seenByHint.
  ///
  /// In fr, this message translates to:
  /// **'Les vues comptent quand les accusés de lecture sont activés.'**
  String get seenByHint;

  /// No description provided for @like.
  ///
  /// In fr, this message translates to:
  /// **'J’aime'**
  String get like;

  /// No description provided for @unlike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime plus'**
  String get unlike;

  /// No description provided for @repost.
  ///
  /// In fr, this message translates to:
  /// **'Repartager'**
  String get repost;

  /// No description provided for @download.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger'**
  String get download;

  /// No description provided for @deleteStatus.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce statut'**
  String get deleteStatus;

  /// No description provided for @justNow.
  ///
  /// In fr, this message translates to:
  /// **'à l’instant'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} min'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} h'**
  String hoursAgo(int count);

  /// No description provided for @you.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get you;

  /// No description provided for @replySent.
  ///
  /// In fr, this message translates to:
  /// **'Réponse envoyée en message privé'**
  String get replySent;

  /// No description provided for @statusSent.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Statut envoyé à 1 contact} other{Statut envoyé à {count} contacts}}'**
  String statusSent(int count);

  /// No description provided for @statusDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Statut supprimé'**
  String get statusDeleted;

  /// No description provided for @statusInGroup.
  ///
  /// In fr, this message translates to:
  /// **'Statut publié dans le groupe'**
  String get statusInGroup;

  /// No description provided for @newStatus.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau statut'**
  String get newStatus;

  /// No description provided for @statusIn.
  ///
  /// In fr, this message translates to:
  /// **'Statut dans {name}'**
  String statusIn(String name);

  /// No description provided for @statusLasts.
  ///
  /// In fr, this message translates to:
  /// **'Disparaît après 24 h'**
  String get statusLasts;

  /// No description provided for @audienceOnlyMe.
  ///
  /// In fr, this message translates to:
  /// **'Personne d’autre que vous ne le verra.'**
  String get audienceOnlyMe;

  /// No description provided for @audienceCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun contact ne le recevra pour l’instant.} =1{Pour 1 contact} other{Pour {count} contacts}}'**
  String audienceCount(int count);

  /// No description provided for @textStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut texte'**
  String get textStatus;

  /// No description provided for @voiceStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut vocal'**
  String get voiceStatus;

  /// No description provided for @voiceStatusLimit.
  ///
  /// In fr, this message translates to:
  /// **'Une minute au plus'**
  String get voiceStatusLimit;

  /// No description provided for @stopRecording.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter l’enregistrement'**
  String get stopRecording;

  /// No description provided for @publish.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get publish;

  /// No description provided for @muteStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Masquer ses statuts'**
  String get muteStatuses;

  /// No description provided for @unmuteStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Réafficher'**
  String get unmuteStatuses;

  /// No description provided for @recentStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Statuts récents'**
  String get recentStatuses;

  /// No description provided for @seenStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Déjà vus'**
  String get seenStatuses;

  /// No description provided for @mutedStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Statuts masqués'**
  String get mutedStatuses;

  /// No description provided for @statusCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 statut} other{{count} statuts}}'**
  String statusCount(int count);

  /// No description provided for @statusPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Qui voit mes statuts'**
  String get statusPrivacy;

  /// No description provided for @myContacts.
  ///
  /// In fr, this message translates to:
  /// **'Mes contacts'**
  String get myContacts;

  /// No description provided for @contactsExcept.
  ///
  /// In fr, this message translates to:
  /// **'Mes contacts sauf…'**
  String get contactsExcept;

  /// No description provided for @onlyThese.
  ///
  /// In fr, this message translates to:
  /// **'Seulement…'**
  String get onlyThese;

  /// No description provided for @statusAudienceHint.
  ///
  /// In fr, this message translates to:
  /// **'Un contact reçoit vos statuts dès que vous lui avez écrit. Le choix vaut pour les prochains statuts, sur cet appareil.'**
  String get statusAudienceHint;

  /// No description provided for @noContactsYet.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez d’abord à quelqu’un.'**
  String get noContactsYet;

  /// No description provided for @noMuted.
  ///
  /// In fr, this message translates to:
  /// **'Aucun statut masqué.'**
  String get noMuted;

  /// No description provided for @seeStatus.
  ///
  /// In fr, this message translates to:
  /// **'Voir le statut'**
  String get seeStatus;

  /// No description provided for @statusReplyLabel.
  ///
  /// In fr, this message translates to:
  /// **'Statut'**
  String get statusReplyLabel;

  /// No description provided for @quickStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut'**
  String get quickStatus;

  /// No description provided for @premiumGradient.
  ///
  /// In fr, this message translates to:
  /// **'le dégradé'**
  String get premiumGradient;

  /// No description provided for @premiumFont.
  ///
  /// In fr, this message translates to:
  /// **'la police'**
  String get premiumFont;

  /// No description provided for @premiumMotion.
  ///
  /// In fr, this message translates to:
  /// **'l’animation'**
  String get premiumMotion;

  /// No description provided for @premiumOnly.
  ///
  /// In fr, this message translates to:
  /// **'Réservé au Premium : {items}. Choisissez un élément gratuit ou passez au Premium.'**
  String premiumOnly(String items);

  /// No description provided for @understood.
  ///
  /// In fr, this message translates to:
  /// **'Compris'**
  String get understood;

  /// No description provided for @yourText.
  ///
  /// In fr, this message translates to:
  /// **'Votre texte'**
  String get yourText;

  /// No description provided for @writeStatus.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre statut…'**
  String get writeStatus;

  /// No description provided for @tabBackground.
  ///
  /// In fr, this message translates to:
  /// **'Fond'**
  String get tabBackground;

  /// No description provided for @tabFont.
  ///
  /// In fr, this message translates to:
  /// **'Police'**
  String get tabFont;

  /// No description provided for @tabEffect.
  ///
  /// In fr, this message translates to:
  /// **'Effet'**
  String get tabEffect;

  /// No description provided for @tabMotion.
  ///
  /// In fr, this message translates to:
  /// **'Animé'**
  String get tabMotion;

  /// No description provided for @colorNumber.
  ///
  /// In fr, this message translates to:
  /// **'Couleur {count}'**
  String colorNumber(int count);

  /// No description provided for @gradientNumber.
  ///
  /// In fr, this message translates to:
  /// **'Dégradé {count}'**
  String gradientNumber(int count);

  /// No description provided for @mediaPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo'**
  String get mediaPhoto;

  /// No description provided for @mediaVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get mediaVideo;

  /// No description provided for @mediaCamera.
  ///
  /// In fr, this message translates to:
  /// **'Appareil photo'**
  String get mediaCamera;

  /// No description provided for @mediaCamcorder.
  ///
  /// In fr, this message translates to:
  /// **'Filmer'**
  String get mediaCamcorder;

  /// No description provided for @addCaption.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une légende…'**
  String get addCaption;

  /// No description provided for @allowDownload.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser le téléchargement'**
  String get allowDownload;

  /// No description provided for @photoOrVideoStatus.
  ///
  /// In fr, this message translates to:
  /// **'Photo ou vidéo'**
  String get photoOrVideoStatus;

  /// No description provided for @mediaTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Fichier trop volumineux (100 Mo au plus).'**
  String get mediaTooLarge;

  /// No description provided for @videoTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Une vidéo de statut dure 5 minutes au plus.'**
  String get videoTooLong;

  /// No description provided for @mediaUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier ne peut pas être lu.'**
  String get mediaUnsupported;

  /// No description provided for @mediaGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier n’est plus disponible.'**
  String get mediaGone;

  /// No description provided for @mediaOff.
  ///
  /// In fr, this message translates to:
  /// **'Les photos et vidéos ne sont pas disponibles pour le moment.'**
  String get mediaOff;

  /// No description provided for @mediaSaved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré'**
  String get mediaSaved;

  /// No description provided for @mediaNotSaved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement impossible.'**
  String get mediaNotSaved;

  /// No description provided for @mediaFiles.
  ///
  /// In fr, this message translates to:
  /// **'Photos et vidéos'**
  String get mediaFiles;

  /// No description provided for @removeMedia.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer les photos et vidéos'**
  String get removeMedia;

  /// No description provided for @removeMediaHint.
  ///
  /// In fr, this message translates to:
  /// **'Les favoris restent. Un fichier supprimé ne peut en général plus être retéléchargé.'**
  String get removeMediaHint;

  /// No description provided for @incomingAudio.
  ///
  /// In fr, this message translates to:
  /// **'Appel vocal entrant…'**
  String get incomingAudio;

  /// No description provided for @incomingVideo.
  ///
  /// In fr, this message translates to:
  /// **'Appel vidéo entrant…'**
  String get incomingVideo;

  /// No description provided for @answerCall.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get answerCall;

  /// No description provided for @declineCall.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get declineCall;

  /// No description provided for @hangUp.
  ///
  /// In fr, this message translates to:
  /// **'Raccrocher'**
  String get hangUp;

  /// No description provided for @muteMic.
  ///
  /// In fr, this message translates to:
  /// **'Couper le micro'**
  String get muteMic;

  /// No description provided for @unmuteMic.
  ///
  /// In fr, this message translates to:
  /// **'Activer le micro'**
  String get unmuteMic;

  /// No description provided for @cameraOn.
  ///
  /// In fr, this message translates to:
  /// **'Activer la caméra'**
  String get cameraOn;

  /// No description provided for @cameraOff.
  ///
  /// In fr, this message translates to:
  /// **'Couper la caméra'**
  String get cameraOff;

  /// No description provided for @speaker.
  ///
  /// In fr, this message translates to:
  /// **'Haut-parleur'**
  String get speaker;

  /// No description provided for @switchCamera.
  ///
  /// In fr, this message translates to:
  /// **'Changer de caméra'**
  String get switchCamera;

  /// No description provided for @callRinging.
  ///
  /// In fr, this message translates to:
  /// **'Sonnerie…'**
  String get callRinging;

  /// No description provided for @callConnecting.
  ///
  /// In fr, this message translates to:
  /// **'Connexion…'**
  String get callConnecting;

  /// No description provided for @callEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Chiffré de bout en bout'**
  String get callEncrypted;

  /// No description provided for @callDeclined.
  ///
  /// In fr, this message translates to:
  /// **'Appel refusé'**
  String get callDeclined;

  /// No description provided for @noAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Pas de réponse'**
  String get noAnswer;

  /// No description provided for @callEnded.
  ///
  /// In fr, this message translates to:
  /// **'Cet appel est terminé'**
  String get callEnded;

  /// No description provided for @callFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’appel n’a pas pu démarrer'**
  String get callFailed;

  /// No description provided for @callsOff.
  ///
  /// In fr, this message translates to:
  /// **'Les appels ne sont pas disponibles pour le moment'**
  String get callsOff;

  /// No description provided for @callNotEncryptable.
  ///
  /// In fr, this message translates to:
  /// **'Les appels ne sont pas disponibles sur cet appareil'**
  String get callNotEncryptable;

  /// No description provided for @callNoMedia.
  ///
  /// In fr, this message translates to:
  /// **'Micro ou caméra non autorisé'**
  String get callNoMedia;

  /// No description provided for @callOtherKey.
  ///
  /// In fr, this message translates to:
  /// **'Appel illisible : raccrochez'**
  String get callOtherKey;

  /// No description provided for @missedCall.
  ///
  /// In fr, this message translates to:
  /// **'Manqué'**
  String get missedCall;

  /// No description provided for @declinedCall.
  ///
  /// In fr, this message translates to:
  /// **'Refusé'**
  String get declinedCall;

  /// No description provided for @outgoingCall.
  ///
  /// In fr, this message translates to:
  /// **'Sortant'**
  String get outgoingCall;

  /// No description provided for @incomingCall.
  ///
  /// In fr, this message translates to:
  /// **'Entrant'**
  String get incomingCall;

  /// No description provided for @noCallsYet.
  ///
  /// In fr, this message translates to:
  /// **'Vos appels apparaîtront ici. Pour appeler quelqu’un, ouvrez sa discussion ou touchez « Nouvel appel ».'**
  String get noCallsYet;

  /// No description provided for @noOneToCall.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez d’abord à quelqu’un : vous pourrez ensuite l’appeler.'**
  String get noOneToCall;

  /// No description provided for @meetingMode.
  ///
  /// In fr, this message translates to:
  /// **'Mode réunion'**
  String get meetingMode;

  /// No description provided for @gallerySeveral.
  ///
  /// In fr, this message translates to:
  /// **'Choisir plusieurs'**
  String get gallerySeveral;

  /// No description provided for @gallery.
  ///
  /// In fr, this message translates to:
  /// **'Galerie'**
  String get gallery;

  /// No description provided for @galleryRefused.
  ///
  /// In fr, this message translates to:
  /// **'GudVib n’a pas accès à vos photos et vidéos.'**
  String get galleryRefused;

  /// No description provided for @galleryEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune photo ni vidéo'**
  String get galleryEmpty;

  /// No description provided for @openSettings.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les réglages'**
  String get openSettings;

  /// No description provided for @mediaDocument.
  ///
  /// In fr, this message translates to:
  /// **'Fichier'**
  String get mediaDocument;

  /// No description provided for @sendFile.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le fichier ?'**
  String get sendFile;

  /// No description provided for @originalWarning.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé tel quel, avec ce que l’appareil y a inscrit (lieu, date).'**
  String get originalWarning;

  /// No description provided for @fileSaved.
  ///
  /// In fr, this message translates to:
  /// **'Fichier enregistré'**
  String get fileSaved;

  /// No description provided for @preparingVideo.
  ///
  /// In fr, this message translates to:
  /// **'Préparation de la vidéo…'**
  String get preparingVideo;

  /// No description provided for @notFoundMessage.
  ///
  /// In fr, this message translates to:
  /// **'Cette page n’existe pas ou a été déplacée.'**
  String get notFoundMessage;

  /// No description provided for @effectNone.
  ///
  /// In fr, this message translates to:
  /// **'Original'**
  String get effectNone;

  /// No description provided for @effectVivid.
  ///
  /// In fr, this message translates to:
  /// **'Vif'**
  String get effectVivid;

  /// No description provided for @effectWarm.
  ///
  /// In fr, this message translates to:
  /// **'Chaud'**
  String get effectWarm;

  /// No description provided for @effectCool.
  ///
  /// In fr, this message translates to:
  /// **'Froid'**
  String get effectCool;

  /// No description provided for @effectMono.
  ///
  /// In fr, this message translates to:
  /// **'Noir et blanc'**
  String get effectMono;

  /// No description provided for @effectSepia.
  ///
  /// In fr, this message translates to:
  /// **'Sépia'**
  String get effectSepia;

  /// No description provided for @effectFade.
  ///
  /// In fr, this message translates to:
  /// **'Fondu'**
  String get effectFade;

  /// No description provided for @effectContrast.
  ///
  /// In fr, this message translates to:
  /// **'Contraste'**
  String get effectContrast;

  /// No description provided for @rotate.
  ///
  /// In fr, this message translates to:
  /// **'Pivoter'**
  String get rotate;

  /// No description provided for @hdHint.
  ///
  /// In fr, this message translates to:
  /// **'HD : la photo part sans être réduite ni compressée'**
  String get hdHint;

  /// No description provided for @backupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde et récupération'**
  String get backupTitle;

  /// No description provided for @backupSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Vos discussions sur un autre appareil'**
  String get backupSubtitle;

  /// No description provided for @backupNever.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sauvegarde'**
  String get backupNever;

  /// No description provided for @backupExplain.
  ///
  /// In fr, this message translates to:
  /// **'Gardez une copie protégée du texte de vos discussions : vous seul pouvez l’ouvrir. Les photos, vidéos, vocaux et messages éphémères ne sont pas inclus. Une fois activée, la sauvegarde se fait chaque jour.'**
  String get backupExplain;

  /// No description provided for @backupEnable.
  ///
  /// In fr, this message translates to:
  /// **'Activer la sauvegarde chiffrée'**
  String get backupEnable;

  /// No description provided for @backupNow.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder maintenant'**
  String get backupNow;

  /// No description provided for @backupShowKey.
  ///
  /// In fr, this message translates to:
  /// **'Voir ma clé de récupération'**
  String get backupShowKey;

  /// No description provided for @backupRestore.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer mes discussions'**
  String get backupRestore;

  /// No description provided for @backupRestoreAction.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer'**
  String get backupRestoreAction;

  /// No description provided for @backupDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la sauvegarde'**
  String get backupDelete;

  /// No description provided for @backupDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'La copie de sauvegarde sera effacée. Vos discussions restent sur cet appareil.'**
  String get backupDeleteQuestion;

  /// No description provided for @backupReplaceQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Une sauvegarde existe déjà. En créer une nouvelle la remplace : restaurez-la d’abord si elle vient d’un autre appareil.'**
  String get backupReplaceQuestion;

  /// No description provided for @backupReplace.
  ///
  /// In fr, this message translates to:
  /// **'Remplacer'**
  String get backupReplace;

  /// No description provided for @backupKeyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Clé de récupération'**
  String get backupKeyTitle;

  /// No description provided for @backupKeyWarning.
  ///
  /// In fr, this message translates to:
  /// **'Notez-la et gardez-la en lieu sûr. Sans elle, personne ne peut ouvrir la sauvegarde, pas même GudVib.'**
  String get backupKeyWarning;

  /// No description provided for @backupKeyNoted.
  ///
  /// In fr, this message translates to:
  /// **'Je l’ai notée'**
  String get backupKeyNoted;

  /// No description provided for @backupWrongKey.
  ///
  /// In fr, this message translates to:
  /// **'Cette clé n’ouvre pas la sauvegarde.'**
  String get backupWrongKey;

  /// No description provided for @backupNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sauvegarde à restaurer.'**
  String get backupNone;

  /// No description provided for @backupFailed.
  ///
  /// In fr, this message translates to:
  /// **'La sauvegarde n’a pas pu se faire. Réessayez.'**
  String get backupFailed;

  /// No description provided for @newDeviceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel appareil connecté'**
  String get newDeviceTitle;

  /// No description provided for @newDeviceMine.
  ///
  /// In fr, this message translates to:
  /// **'C’est moi'**
  String get newDeviceMine;

  /// No description provided for @backupSavedAt.
  ///
  /// In fr, this message translates to:
  /// **'Dernière sauvegarde : {date}'**
  String backupSavedAt(String date);

  /// No description provided for @backupRestored.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Rien à ajouter : tout est déjà là.} =1{1 message restauré} other{{count} messages restaurés}}'**
  String backupRestored(int count);

  /// No description provided for @newDeviceText.
  ///
  /// In fr, this message translates to:
  /// **'Un appareil {platform} vient de se connecter à votre compte. Si ce n’est pas vous, déconnectez-le.'**
  String newDeviceText(String platform);

  /// No description provided for @myData.
  ///
  /// In fr, this message translates to:
  /// **'Mes données'**
  String get myData;

  /// No description provided for @myDataSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Les télécharger ou supprimer mon compte'**
  String get myDataSubtitle;

  /// No description provided for @myDataKept.
  ///
  /// In fr, this message translates to:
  /// **'Ce que GudVib conserve'**
  String get myDataKept;

  /// No description provided for @myDataAccount.
  ///
  /// In fr, this message translates to:
  /// **'Votre pseudo, votre nom, vos réglages et les groupes dont vous êtes membre.'**
  String get myDataAccount;

  /// No description provided for @myDataDevices.
  ///
  /// In fr, this message translates to:
  /// **'Vos appareils connectés.'**
  String get myDataDevices;

  /// No description provided for @myDataDurations.
  ///
  /// In fr, this message translates to:
  /// **'Messages non remis : 30 jours au plus. Fichiers et vocaux d’une discussion : effacés 2 jours après leur téléchargement, 10 jours au plus. Fichiers d’un canal ou d’un groupe public : 45 jours. Appels : 30 jours. Activité de sécurité : 90 jours.'**
  String get myDataDurations;

  /// No description provided for @myDataSealed.
  ///
  /// In fr, this message translates to:
  /// **'GudVib ne peut pas lire vos messages.'**
  String get myDataSealed;

  /// No description provided for @myDataDownload.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger mes données'**
  String get myDataDownload;

  /// No description provided for @myDataSaved.
  ///
  /// In fr, this message translates to:
  /// **'Fichier enregistré.'**
  String get myDataSaved;

  /// No description provided for @deleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In fr, this message translates to:
  /// **'La suppression est immédiate et définitive : profil, fichiers envoyés et discussions à deux sont effacés, et cet appareil est vidé. Ce que vos contacts ont déjà reçu reste chez eux.'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountType.
  ///
  /// In fr, this message translates to:
  /// **'Pour confirmer, écrivez votre pseudo : {name}'**
  String deleteAccountType(String name);

  /// No description provided for @deleteAccountPin.
  ///
  /// In fr, this message translates to:
  /// **'Code à 4 chiffres'**
  String get deleteAccountPin;

  /// No description provided for @deleteForGood.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get deleteForGood;

  /// No description provided for @tabSpaces.
  ///
  /// In fr, this message translates to:
  /// **'Espaces'**
  String get tabSpaces;

  /// No description provided for @takePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In fr, this message translates to:
  /// **'Choisir dans la galerie'**
  String get chooseFromGallery;

  /// No description provided for @photoFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de lire cette photo.'**
  String get photoFailed;

  /// No description provided for @report.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get report;

  /// No description provided for @reportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler @{username}'**
  String reportTitle(String username);

  /// No description provided for @reportSpam.
  ///
  /// In fr, this message translates to:
  /// **'Spam'**
  String get reportSpam;

  /// No description provided for @reportHarassment.
  ///
  /// In fr, this message translates to:
  /// **'Harcèlement'**
  String get reportHarassment;

  /// No description provided for @reportImpersonation.
  ///
  /// In fr, this message translates to:
  /// **'Usurpation d’identité'**
  String get reportImpersonation;

  /// No description provided for @reportIllegal.
  ///
  /// In fr, this message translates to:
  /// **'Contenu illégal'**
  String get reportIllegal;

  /// No description provided for @reportOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get reportOther;

  /// No description provided for @reportDetails.
  ///
  /// In fr, this message translates to:
  /// **'Précisions (facultatif)'**
  String get reportDetails;

  /// No description provided for @reportSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In fr, this message translates to:
  /// **'Signalement envoyé. Merci.'**
  String get reportSent;

  /// No description provided for @contactsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Contacts'**
  String get contactsTitle;

  /// No description provided for @contactsOnGudVib.
  ///
  /// In fr, this message translates to:
  /// **'Vos contacts sur GudVib'**
  String get contactsOnGudVib;

  /// No description provided for @contactsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun contact pour l’instant. Cherchez quelqu’un ci-dessus, ou invitez vos proches.'**
  String get contactsEmpty;

  /// No description provided for @saveContact.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter à mes contacts'**
  String get saveContact;

  /// No description provided for @removeContact.
  ///
  /// In fr, this message translates to:
  /// **'Retirer de mes contacts'**
  String get removeContact;

  /// No description provided for @moreOptions.
  ///
  /// In fr, this message translates to:
  /// **'Plus d’options'**
  String get moreOptions;

  /// No description provided for @notificationsClosedHint.
  ///
  /// In fr, this message translates to:
  /// **'Application fermée, la notification affiche le nom et l’aperçu, avec « Répondre » et « Marquer comme lu ». Un appel sonne en plein écran. Une discussion verrouillée ne montre pas son contenu.'**
  String get notificationsClosedHint;

  /// No description provided for @notifyPreview.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu du message'**
  String get notifyPreview;

  /// No description provided for @notifyPreviewHint.
  ///
  /// In fr, this message translates to:
  /// **'Jamais pour les discussions verrouillées'**
  String get notifyPreviewHint;

  /// No description provided for @notifyVibrate.
  ///
  /// In fr, this message translates to:
  /// **'Vibrer'**
  String get notifyVibrate;

  /// No description provided for @mute.
  ///
  /// In fr, this message translates to:
  /// **'Mettre en sourdine'**
  String get mute;

  /// No description provided for @unmute.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver le son'**
  String get unmute;

  /// No description provided for @newMessageAlert.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau message'**
  String get newMessageAlert;

  /// No description provided for @openAction.
  ///
  /// In fr, this message translates to:
  /// **'Voir'**
  String get openAction;

  /// No description provided for @personalInfo.
  ///
  /// In fr, this message translates to:
  /// **'Mes informations'**
  String get personalInfo;

  /// No description provided for @personalInfoPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Vos connexions acceptées voient ces informations sur votre profil. Touchez l’œil pour en masquer une. Le prénom et le nom servent aussi à vous trouver par la recherche.'**
  String get personalInfoPrivate;

  /// No description provided for @firstName.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get lastName;

  /// No description provided for @city.
  ///
  /// In fr, this message translates to:
  /// **'Ville'**
  String get city;

  /// No description provided for @email.
  ///
  /// In fr, this message translates to:
  /// **'E-mail'**
  String get email;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail incorrecte'**
  String get emailInvalid;

  /// No description provided for @birthDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de naissance'**
  String get birthDate;

  /// No description provided for @situation.
  ///
  /// In fr, this message translates to:
  /// **'Situation'**
  String get situation;

  /// No description provided for @notSpecified.
  ///
  /// In fr, this message translates to:
  /// **'Non précisé'**
  String get notSpecified;

  /// No description provided for @situationSingle.
  ///
  /// In fr, this message translates to:
  /// **'Célibataire'**
  String get situationSingle;

  /// No description provided for @situationRelationship.
  ///
  /// In fr, this message translates to:
  /// **'En couple'**
  String get situationRelationship;

  /// No description provided for @situationMarried.
  ///
  /// In fr, this message translates to:
  /// **'Marié(e)'**
  String get situationMarried;

  /// No description provided for @faqTitle.
  ///
  /// In fr, this message translates to:
  /// **'Questions fréquentes'**
  String get faqTitle;

  /// No description provided for @faqContactsQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment trouver quelqu’un ?'**
  String get faqContactsQ;

  /// No description provided for @faqContactsA.
  ///
  /// In fr, this message translates to:
  /// **'Cherchez son nom, son pseudo, son adresse e-mail ou son numéro, puis envoyez une demande de connexion. Sous vos contacts, GudVib peut aussi proposer les personnes de votre répertoire, et « À proximité » montre celles qui sont près de vous et cherchent aussi.'**
  String get faqContactsA;

  /// No description provided for @faqEncryptionQ.
  ///
  /// In fr, this message translates to:
  /// **'Mes messages sont-ils privés ?'**
  String get faqEncryptionQ;

  /// No description provided for @faqEncryptionA.
  ///
  /// In fr, this message translates to:
  /// **'Vos messages, vocaux, fichiers et statuts sont protégés : GudVib ne peut pas les lire. La photo de profil et le pseudo, eux, sont visibles. Aucun système n’est inviolable.'**
  String get faqEncryptionA;

  /// No description provided for @faqNotificationsQ.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi rien n’arrive quand l’application est fermée ?'**
  String get faqNotificationsQ;

  /// No description provided for @faqNotificationsA.
  ///
  /// In fr, this message translates to:
  /// **'Si vous avez autorisé les notifications, votre téléphone affiche le nom et l’aperçu même quand l’application est fermée. Réglez l’aperçu dans Notifications.'**
  String get faqNotificationsA;

  /// No description provided for @faqNewPhoneQ.
  ///
  /// In fr, this message translates to:
  /// **'Que se passe-t-il si je change de téléphone ?'**
  String get faqNewPhoneQ;

  /// No description provided for @faqNewPhoneA.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous avec le même compte Google. Pour retrouver l’historique, activez la sauvegarde avant et gardez sa clé.'**
  String get faqNewPhoneA;

  /// No description provided for @faqPinQ.
  ///
  /// In fr, this message translates to:
  /// **'J’ai oublié mon code à 4 chiffres'**
  String get faqPinQ;

  /// No description provided for @faqPinA.
  ///
  /// In fr, this message translates to:
  /// **'Sur l’écran de verrouillage de l’application, touchez « Code oublié ? » puis déverrouillez votre téléphone : vous choisissez un nouveau code sans rien perdre. Pour le code de connexion au compte, la réinitialisation prend un délai, pour protéger votre compte.'**
  String get faqPinA;

  /// No description provided for @faqDeleteQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment supprimer mon compte ?'**
  String get faqDeleteQ;

  /// No description provided for @faqDeleteA.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres, Confidentialité et sécurité, Confidentialité, puis « Mes données ». La suppression est définitive.'**
  String get faqDeleteA;

  /// No description provided for @contactUs.
  ///
  /// In fr, this message translates to:
  /// **'Nous contacter'**
  String get contactUs;

  /// No description provided for @reportProblem.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un problème'**
  String get reportProblem;

  /// No description provided for @privacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get privacyPolicy;

  /// No description provided for @categoryHelp.
  ///
  /// In fr, this message translates to:
  /// **'Question'**
  String get categoryHelp;

  /// No description provided for @categoryBug.
  ///
  /// In fr, this message translates to:
  /// **'Problème'**
  String get categoryBug;

  /// No description provided for @categoryIdea.
  ///
  /// In fr, this message translates to:
  /// **'Idée'**
  String get categoryIdea;

  /// No description provided for @yourMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre message'**
  String get yourMessage;

  /// No description provided for @supportHint.
  ///
  /// In fr, this message translates to:
  /// **'N’y mettez ni code, ni mot de passe, ni message privé.'**
  String get supportHint;

  /// No description provided for @messageSent.
  ///
  /// In fr, this message translates to:
  /// **'Message envoyé. Merci !'**
  String get messageSent;

  /// No description provided for @wallpaperTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fond d’écran'**
  String get wallpaperTitle;

  /// No description provided for @wallpaperAuto.
  ///
  /// In fr, this message translates to:
  /// **'Auto'**
  String get wallpaperAuto;

  /// No description provided for @wallpaperDefault.
  ///
  /// In fr, this message translates to:
  /// **'Général'**
  String get wallpaperDefault;

  /// No description provided for @wallpaperPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo'**
  String get wallpaperPhoto;

  /// No description provided for @inviteScan.
  ///
  /// In fr, this message translates to:
  /// **'Scannez pour découvrir GudVib'**
  String get inviteScan;

  /// No description provided for @inviteShare.
  ///
  /// In fr, this message translates to:
  /// **'Partager l’invitation'**
  String get inviteShare;

  /// No description provided for @inviteCopy.
  ///
  /// In fr, this message translates to:
  /// **'Copier le message'**
  String get inviteCopy;

  /// No description provided for @encryptionNoEngine.
  ///
  /// In fr, this message translates to:
  /// **'GudVib n’a pas pu démarrer correctement. Fermez l’application puis rouvrez-la.'**
  String get encryptionNoEngine;

  /// No description provided for @encryptionKeysLost.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone doit être reconnecté. Touchez « Réparer », puis reconnectez-vous.'**
  String get encryptionKeysLost;

  /// No description provided for @encryptionFailed.
  ///
  /// In fr, this message translates to:
  /// **'La messagerie n’a pas pu démarrer.'**
  String get encryptionFailed;

  /// No description provided for @repair.
  ///
  /// In fr, this message translates to:
  /// **'Réparer'**
  String get repair;

  /// No description provided for @broadcastNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau broadcast'**
  String get broadcastNew;

  /// No description provided for @broadcastName.
  ///
  /// In fr, this message translates to:
  /// **'Nom (facultatif)'**
  String get broadcastName;

  /// No description provided for @broadcastHint.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez une fois : chacun reçoit le message dans sa discussion avec vous, sans voir les autres. Jusqu’à 200 personnes.'**
  String get broadcastHint;

  /// No description provided for @broadcastSent.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé à {reached} sur {total}'**
  String broadcastSent(int reached, int total);

  /// No description provided for @subscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get subscription;

  /// No description provided for @premiumSoon.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’est pas encore ouvert.'**
  String get premiumSoon;

  /// No description provided for @planFree.
  ///
  /// In fr, this message translates to:
  /// **'Gratuit'**
  String get planFree;

  /// No description provided for @freeEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Messages et appels chiffrés'**
  String get freeEncrypted;

  /// No description provided for @freeVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéos jusqu’à 100 Mo'**
  String get freeVideo;

  /// No description provided for @freeBroadcast.
  ///
  /// In fr, this message translates to:
  /// **'Broadcast jusqu’à 200 personnes'**
  String get freeBroadcast;

  /// No description provided for @freeStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statuts visibles 24 heures'**
  String get freeStatus;

  /// No description provided for @premiumBadge.
  ///
  /// In fr, this message translates to:
  /// **'Badge de vérification'**
  String get premiumBadge;

  /// No description provided for @premiumVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéos jusqu’à 250 Mo'**
  String get premiumVideo;

  /// No description provided for @premiumBroadcast.
  ///
  /// In fr, this message translates to:
  /// **'Broadcast sans limite de personnes'**
  String get premiumBroadcast;

  /// No description provided for @premiumStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statuts jusqu’à 7 jours'**
  String get premiumStatus;

  /// No description provided for @premiumStyles.
  ///
  /// In fr, this message translates to:
  /// **'Plus de polices, de dégradés et d’animations'**
  String get premiumStyles;

  /// No description provided for @notSecure.
  ///
  /// In fr, this message translates to:
  /// **'Non protégé'**
  String get notSecure;

  /// No description provided for @pageError.
  ///
  /// In fr, this message translates to:
  /// **'La page ne s’est pas chargée.'**
  String get pageError;

  /// No description provided for @browserForward.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get browserForward;

  /// No description provided for @browserOutside.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir dans le navigateur'**
  String get browserOutside;

  /// No description provided for @linkPreviews.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu des liens'**
  String get linkPreviews;

  /// No description provided for @linkPreviewsHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre téléphone lit la page avant l’envoi ; le destinataire ne contacte pas le site.'**
  String get linkPreviewsHint;

  /// No description provided for @captureChats.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser les captures de nos discussions'**
  String get captureChats;

  /// No description provided for @captureStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser les captures de mes statuts'**
  String get captureStatuses;

  /// No description provided for @captureProfile.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser les captures de mon profil'**
  String get captureProfile;

  /// No description provided for @captureHint.
  ///
  /// In fr, this message translates to:
  /// **'Le blocage n’agit que sur les téléphones Android, et n’empêche pas de photographier l’écran avec un autre appareil. Pour une discussion, il s’applique dès votre prochain message.'**
  String get captureHint;

  /// No description provided for @viewPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Voir la photo'**
  String get viewPhoto;

  /// No description provided for @accountsHint.
  ///
  /// In fr, this message translates to:
  /// **'Les notifications n’arrivent que pour le compte affiché.'**
  String get accountsHint;

  /// No description provided for @switchAccount.
  ///
  /// In fr, this message translates to:
  /// **'Changer de compte'**
  String get switchAccount;

  /// No description provided for @accountPin.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe (PIN)'**
  String get accountPin;

  /// No description provided for @accountRecovery.
  ///
  /// In fr, this message translates to:
  /// **'Récupération du compte'**
  String get accountRecovery;

  /// No description provided for @accountRecoveryHint.
  ///
  /// In fr, this message translates to:
  /// **'Par votre compte Google'**
  String get accountRecoveryHint;

  /// No description provided for @accountRecoveryText.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte GudVib se récupère en vous connectant avec la même adresse Google : gardez-la accessible. Sur un nouveau téléphone, GudVib demande aussi votre PIN ; s’il est oublié, sa réinitialisation est proposée à l’écran du PIN. Les messages, eux, se récupèrent avec la sauvegarde.'**
  String get accountRecoveryText;

  /// No description provided for @addAccount.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un compte'**
  String get addAccount;

  /// No description provided for @messageSound.
  ///
  /// In fr, this message translates to:
  /// **'Son des messages'**
  String get messageSound;

  /// No description provided for @soundNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun'**
  String get soundNone;

  /// No description provided for @chatBackup.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde des discussions'**
  String get chatBackup;

  /// No description provided for @networkUsage.
  ///
  /// In fr, this message translates to:
  /// **'Utilisation du réseau'**
  String get networkUsage;

  /// No description provided for @bytesSent.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé'**
  String get bytesSent;

  /// No description provided for @bytesReceived.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get bytesReceived;

  /// No description provided for @bytesTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get bytesTotal;

  /// No description provided for @networkUsageHint.
  ///
  /// In fr, this message translates to:
  /// **'Messages, photos et fichiers de GudVib. Les appels et les pages ouvertes dans le navigateur ne sont pas comptés.'**
  String get networkUsageHint;

  /// No description provided for @reset.
  ///
  /// In fr, this message translates to:
  /// **'Remettre à zéro'**
  String get reset;

  /// No description provided for @proxy.
  ///
  /// In fr, this message translates to:
  /// **'Proxy'**
  String get proxy;

  /// No description provided for @proxyHint.
  ///
  /// In fr, this message translates to:
  /// **'Faites passer les messages et fichiers de GudVib par un serveur proxy. Les appels et le navigateur intégré ne l’utilisent pas.'**
  String get proxyHint;

  /// No description provided for @proxyAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse et port'**
  String get proxyAddress;

  /// No description provided for @proxyInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez une adresse suivie d’un port, par exemple 192.168.1.10:8080.'**
  String get proxyInvalid;

  /// No description provided for @proxyOn.
  ///
  /// In fr, this message translates to:
  /// **'Proxy activé'**
  String get proxyOn;

  /// No description provided for @proxyOff.
  ///
  /// In fr, this message translates to:
  /// **'Proxy désactivé'**
  String get proxyOff;

  /// No description provided for @proxyRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le proxy'**
  String get proxyRemove;

  /// No description provided for @chatHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique des discussions'**
  String get chatHistory;

  /// No description provided for @chatHistoryHint.
  ///
  /// In fr, this message translates to:
  /// **'L’historique n’est que sur cet appareil. Exportez une discussion, ou videz tout.'**
  String get chatHistoryHint;

  /// No description provided for @clearAllChats.
  ///
  /// In fr, this message translates to:
  /// **'Effacer toutes les discussions'**
  String get clearAllChats;

  /// No description provided for @clearAllChatsQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Tous les messages seront effacés de cet appareil. C’est définitif.'**
  String get clearAllChatsQuestion;

  /// No description provided for @transferChats.
  ///
  /// In fr, this message translates to:
  /// **'Transférer les discussions'**
  String get transferChats;

  /// No description provided for @transferChatsHint.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegardez ici, restaurez sur le nouveau téléphone'**
  String get transferChatsHint;

  /// No description provided for @ephemeralHint.
  ///
  /// In fr, this message translates to:
  /// **'Pour mes discussions à deux qui n’ont pas leur propre réglage.'**
  String get ephemeralHint;

  /// No description provided for @appColor.
  ///
  /// In fr, this message translates to:
  /// **'Thème de l’application'**
  String get appColor;

  /// No description provided for @bubbles.
  ///
  /// In fr, this message translates to:
  /// **'Bulles de discussion'**
  String get bubbles;

  /// No description provided for @appIcon.
  ///
  /// In fr, this message translates to:
  /// **'Icône de l’application'**
  String get appIcon;

  /// No description provided for @appIconHint.
  ///
  /// In fr, this message translates to:
  /// **'Les trois dernières sont discrètes : icône et nom changent sur l’écran d’accueil. Les réglages du téléphone affichent toujours GudVib.'**
  String get appIconHint;

  /// No description provided for @appIconChanged.
  ///
  /// In fr, this message translates to:
  /// **'Icône changée. Elle peut mettre un moment à apparaître.'**
  String get appIconChanged;

  /// No description provided for @appIconFailed.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone n’a pas accepté la nouvelle icône.'**
  String get appIconFailed;

  /// No description provided for @iconNotes.
  ///
  /// In fr, this message translates to:
  /// **'Notes'**
  String get iconNotes;

  /// No description provided for @iconCalculator.
  ///
  /// In fr, this message translates to:
  /// **'Calculatrice'**
  String get iconCalculator;

  /// No description provided for @iconWeather.
  ///
  /// In fr, this message translates to:
  /// **'Météo'**
  String get iconWeather;

  /// No description provided for @wallpaperLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get wallpaperLight;

  /// No description provided for @wallpaperDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get wallpaperDark;

  /// No description provided for @channels.
  ///
  /// In fr, this message translates to:
  /// **'Canaux'**
  String get channels;

  /// No description provided for @createChannel.
  ///
  /// In fr, this message translates to:
  /// **'Créer un canal'**
  String get createChannel;

  /// No description provided for @findChannels.
  ///
  /// In fr, this message translates to:
  /// **'Trouver des canaux'**
  String get findChannels;

  /// No description provided for @noChannels.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne suivez aucun canal. Créez le vôtre ou cherchez-en un.'**
  String get noChannels;

  /// No description provided for @channelsFailed.
  ///
  /// In fr, this message translates to:
  /// **'Les canaux ne se chargent pas.'**
  String get channelsFailed;

  /// No description provided for @channelName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du canal'**
  String get channelName;

  /// No description provided for @channelAbout.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get channelAbout;

  /// No description provided for @channelPublicHint.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde peut le trouver et s’y abonner.'**
  String get channelPublicHint;

  /// No description provided for @channelHandle.
  ///
  /// In fr, this message translates to:
  /// **'Identifiant du canal'**
  String get channelHandle;

  /// No description provided for @channelHandleTaken.
  ///
  /// In fr, this message translates to:
  /// **'Cet identifiant est déjà pris.'**
  String get channelHandleTaken;

  /// No description provided for @channelFieldsError.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un nom, et pour un canal public un identifiant de 3 à 30 lettres, chiffres, points ou _ commençant par une lettre.'**
  String get channelFieldsError;

  /// No description provided for @channelNotEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Un canal n’est pas chiffré de bout en bout : c’est une diffusion publique que GudVib peut lire et modérer. Vos discussions et groupes restent chiffrés.'**
  String get channelNotEncrypted;

  /// No description provided for @channelNotEncryptedShort.
  ///
  /// In fr, this message translates to:
  /// **'non chiffré de bout en bout'**
  String get channelNotEncryptedShort;

  /// No description provided for @channelSearchHint.
  ///
  /// In fr, this message translates to:
  /// **'Nom ou @identifiant'**
  String get channelSearchHint;

  /// No description provided for @noChannelFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun canal trouvé.'**
  String get noChannelFound;

  /// No description provided for @channelGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce canal n’existe plus ou est privé.'**
  String get channelGone;

  /// No description provided for @channelNoPost.
  ///
  /// In fr, this message translates to:
  /// **'Aucune publication pour le moment.'**
  String get channelNoPost;

  /// No description provided for @channelOlder.
  ///
  /// In fr, this message translates to:
  /// **'Voir les précédentes'**
  String get channelOlder;

  /// No description provided for @channelSubscribe.
  ///
  /// In fr, this message translates to:
  /// **'S’abonner'**
  String get channelSubscribe;

  /// No description provided for @channelUnsubscribe.
  ///
  /// In fr, this message translates to:
  /// **'Se désabonner de ce canal'**
  String get channelUnsubscribe;

  /// No description provided for @channelInfo.
  ///
  /// In fr, this message translates to:
  /// **'Infos du canal'**
  String get channelInfo;

  /// No description provided for @channelSign.
  ///
  /// In fr, this message translates to:
  /// **'Signer'**
  String get channelSign;

  /// No description provided for @channelAllowComments.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires'**
  String get channelAllowComments;

  /// No description provided for @channelAllowReactions.
  ///
  /// In fr, this message translates to:
  /// **'Réactions'**
  String get channelAllowReactions;

  /// No description provided for @channelAllowSharing.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser le partage'**
  String get channelAllowSharing;

  /// No description provided for @channelSchedule.
  ///
  /// In fr, this message translates to:
  /// **'Programmer'**
  String get channelSchedule;

  /// No description provided for @channelScheduled.
  ///
  /// In fr, this message translates to:
  /// **'programmée'**
  String get channelScheduled;

  /// No description provided for @channelEdited.
  ///
  /// In fr, this message translates to:
  /// **'modifiée'**
  String get channelEdited;

  /// No description provided for @channelWrite.
  ///
  /// In fr, this message translates to:
  /// **'Écrire une publication'**
  String get channelWrite;

  /// No description provided for @channelPublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get channelPublish;

  /// No description provided for @channelEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get channelEdit;

  /// No description provided for @channelDeletePost.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cette publication pour tous ?'**
  String get channelDeletePost;

  /// No description provided for @channelPostMenu.
  ///
  /// In fr, this message translates to:
  /// **'Options de la publication'**
  String get channelPostMenu;

  /// No description provided for @channelAddReaction.
  ///
  /// In fr, this message translates to:
  /// **'Réagir'**
  String get channelAddReaction;

  /// No description provided for @channelComments.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires'**
  String get channelComments;

  /// No description provided for @channelComment.
  ///
  /// In fr, this message translates to:
  /// **'Commenter'**
  String get channelComment;

  /// No description provided for @channelSubscribeToComment.
  ///
  /// In fr, this message translates to:
  /// **'Abonnez-vous pour commenter.'**
  String get channelSubscribeToComment;

  /// No description provided for @channelReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get channelReport;

  /// No description provided for @channelReported.
  ///
  /// In fr, this message translates to:
  /// **'Signalement envoyé. Merci.'**
  String get channelReported;

  /// No description provided for @reasonSpam.
  ///
  /// In fr, this message translates to:
  /// **'Spam'**
  String get reasonSpam;

  /// No description provided for @reasonAbuse.
  ///
  /// In fr, this message translates to:
  /// **'Harcèlement ou haine'**
  String get reasonAbuse;

  /// No description provided for @reasonIllegal.
  ///
  /// In fr, this message translates to:
  /// **'Contenu illégal'**
  String get reasonIllegal;

  /// No description provided for @reasonSexual.
  ///
  /// In fr, this message translates to:
  /// **'Contenu sexuel'**
  String get reasonSexual;

  /// No description provided for @reasonViolence.
  ///
  /// In fr, this message translates to:
  /// **'Violence'**
  String get reasonViolence;

  /// No description provided for @reasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get reasonOther;

  /// No description provided for @channelMute.
  ///
  /// In fr, this message translates to:
  /// **'Mettre en sourdine'**
  String get channelMute;

  /// No description provided for @channelAdmins.
  ///
  /// In fr, this message translates to:
  /// **'Administrateurs'**
  String get channelAdmins;

  /// No description provided for @channelAdminUsername.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo d’un abonné'**
  String get channelAdminUsername;

  /// No description provided for @channelMakeAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Nommer'**
  String get channelMakeAdmin;

  /// No description provided for @channelRemoveAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get channelRemoveAdmin;

  /// No description provided for @channelAdminSaved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré'**
  String get channelAdminSaved;

  /// No description provided for @channelDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le canal'**
  String get channelDelete;

  /// No description provided for @channelDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Le canal et toutes ses publications seront supprimés pour tout le monde.'**
  String get channelDeleteQuestion;

  /// No description provided for @subscriberCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{aucun abonné} =1{1 abonné} other{{count} abonnés}}'**
  String subscriberCount(int count);

  /// No description provided for @channelCommentCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Commenter} =1{1 commentaire} other{{count} commentaires}}'**
  String channelCommentCount(int count);

  /// No description provided for @share.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get share;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @channelFollower.
  ///
  /// In fr, this message translates to:
  /// **'Abonné'**
  String get channelFollower;

  /// No description provided for @channelsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun canal'**
  String get channelsEmptyTitle;

  /// No description provided for @phoneNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone (facultatif)'**
  String get phoneNumber;

  /// No description provided for @phoneHint.
  ///
  /// In fr, this message translates to:
  /// **'Avec l’indicatif du pays. Ceux qui le connaissent pourront vous trouver.'**
  String get phoneHint;

  /// No description provided for @phoneSaved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré : numéro finissant par {end}. Saisissez-en un autre pour le changer.'**
  String phoneSaved(String end);

  /// No description provided for @phoneInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Numéro non valide : commencez par + et l’indicatif du pays.'**
  String get phoneInvalid;

  /// No description provided for @searchTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get searchTitle;

  /// No description provided for @searchPeopleSection.
  ///
  /// In fr, this message translates to:
  /// **'Personnes'**
  String get searchPeopleSection;

  /// No description provided for @searchGroupsSection.
  ///
  /// In fr, this message translates to:
  /// **'Mes groupes'**
  String get searchGroupsSection;

  /// No description provided for @searchChannelsSection.
  ///
  /// In fr, this message translates to:
  /// **'Canaux'**
  String get searchChannelsSection;

  /// No description provided for @searchHelp.
  ///
  /// In fr, this message translates to:
  /// **'Au moins 3 caractères : nom complet, pseudo, adresse e-mail ou numéro (+…).'**
  String get searchHelp;

  /// No description provided for @requestSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer une demande de connexion'**
  String get requestSend;

  /// No description provided for @requestSent.
  ///
  /// In fr, this message translates to:
  /// **'Demande de connexion envoyée'**
  String get requestSent;

  /// No description provided for @requestCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la demande'**
  String get requestCancel;

  /// No description provided for @requestAccept.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get requestAccept;

  /// No description provided for @requestRefuse.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get requestRefuse;

  /// No description provided for @requestAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Connexion acceptée : vous pouvez communiquer.'**
  String get requestAccepted;

  /// No description provided for @requestsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Demandes de connexion'**
  String get requestsTitle;

  /// No description provided for @segmentPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Privés'**
  String get segmentPrivate;

  /// No description provided for @segmentPublic.
  ///
  /// In fr, this message translates to:
  /// **'Publics'**
  String get segmentPublic;

  /// No description provided for @findGroups.
  ///
  /// In fr, this message translates to:
  /// **'Trouver un groupe public'**
  String get findGroups;

  /// No description provided for @createPublicGroup.
  ///
  /// In fr, this message translates to:
  /// **'Créer un groupe public'**
  String get createPublicGroup;

  /// No description provided for @publicGroupsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun groupe public'**
  String get publicGroupsEmptyTitle;

  /// No description provided for @noPublicGroups.
  ///
  /// In fr, this message translates to:
  /// **'Créez-en un, ou rejoignez-en un.'**
  String get noPublicGroups;

  /// No description provided for @noPublicGroupFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun groupe public trouvé.'**
  String get noPublicGroupFound;

  /// No description provided for @publicGroupHandle.
  ///
  /// In fr, this message translates to:
  /// **'Identifiant du groupe'**
  String get publicGroupHandle;

  /// No description provided for @publicGroupHint.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde peut le trouver et le rejoindre.'**
  String get publicGroupHint;

  /// No description provided for @publicGroupNotEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Un groupe public n’est pas chiffré de bout en bout : tout le monde peut y entrer, et GudVib peut le lire et le modérer. Vos discussions et groupes privés restent chiffrés.'**
  String get publicGroupNotEncrypted;

  /// No description provided for @groupJoin.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre'**
  String get groupJoin;

  /// No description provided for @groupRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez été retiré de ce groupe.'**
  String get groupRemoved;

  /// No description provided for @groupFull.
  ///
  /// In fr, this message translates to:
  /// **'Ce groupe est complet (5 000 membres).'**
  String get groupFull;

  /// No description provided for @groupExpel.
  ///
  /// In fr, this message translates to:
  /// **'Retirer du groupe'**
  String get groupExpel;

  /// No description provided for @groupExpelQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Retirer {name} ? Cette personne ne pourra plus revenir.'**
  String groupExpelQuestion(String name);

  /// No description provided for @groupWrite.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un message'**
  String get groupWrite;

  /// No description provided for @groupSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get groupSend;

  /// No description provided for @groupNoMessage.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message pour le moment.'**
  String get groupNoMessage;

  /// No description provided for @groupDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le groupe'**
  String get groupDelete;

  /// No description provided for @groupDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Le groupe et tous ses messages seront supprimés pour tout le monde.'**
  String get groupDeleteQuestion;

  /// No description provided for @groupLeave.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le groupe'**
  String get groupLeave;

  /// No description provided for @openComments.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser les commentaires'**
  String get openComments;

  /// No description provided for @closeComments.
  ///
  /// In fr, this message translates to:
  /// **'Fermer les commentaires'**
  String get closeComments;

  /// No description provided for @groupPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Privé'**
  String get groupPrivate;

  /// No description provided for @groupPublic.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get groupPublic;

  /// No description provided for @privateGroupHint.
  ///
  /// In fr, this message translates to:
  /// **'Chiffré. Vous n’ajoutez que vos contacts.'**
  String get privateGroupHint;

  /// No description provided for @channelLimit.
  ///
  /// In fr, this message translates to:
  /// **'Sans abonnement, vous pouvez créer 20 canaux au plus.'**
  String get channelLimit;

  /// No description provided for @groupLimit.
  ///
  /// In fr, this message translates to:
  /// **'Sans abonnement, vous pouvez créer 20 groupes au plus.'**
  String get groupLimit;

  /// No description provided for @discover.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir'**
  String get discover;

  /// No description provided for @nothingFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat'**
  String get nothingFound;

  /// No description provided for @newSpace.
  ///
  /// In fr, this message translates to:
  /// **'Créer'**
  String get newSpace;

  /// No description provided for @kindGroup.
  ///
  /// In fr, this message translates to:
  /// **'Groupe'**
  String get kindGroup;

  /// No description provided for @kindChannel.
  ///
  /// In fr, this message translates to:
  /// **'Canal'**
  String get kindChannel;

  /// No description provided for @forward.
  ///
  /// In fr, this message translates to:
  /// **'Transférer'**
  String get forward;

  /// No description provided for @forwardTo.
  ///
  /// In fr, this message translates to:
  /// **'Transférer à'**
  String get forwardTo;

  /// No description provided for @renameContact.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le nom'**
  String get renameContact;

  /// No description provided for @renameContactNote.
  ///
  /// In fr, this message translates to:
  /// **'Visible par vous seulement'**
  String get renameContactNote;

  /// No description provided for @forwardedMark.
  ///
  /// In fr, this message translates to:
  /// **'Transféré'**
  String get forwardedMark;

  /// No description provided for @forwarded.
  ///
  /// In fr, this message translates to:
  /// **'Message transféré'**
  String get forwarded;

  /// No description provided for @archive.
  ///
  /// In fr, this message translates to:
  /// **'Archiver'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In fr, this message translates to:
  /// **'Désarchiver'**
  String get unarchive;

  /// No description provided for @sharedMedia.
  ///
  /// In fr, this message translates to:
  /// **'Médias, documents et liens'**
  String get sharedMedia;

  /// No description provided for @sharedPhotos.
  ///
  /// In fr, this message translates to:
  /// **'Médias'**
  String get sharedPhotos;

  /// No description provided for @sharedDocuments.
  ///
  /// In fr, this message translates to:
  /// **'Documents'**
  String get sharedDocuments;

  /// No description provided for @sharedLinks.
  ///
  /// In fr, this message translates to:
  /// **'Liens'**
  String get sharedLinks;

  /// No description provided for @nothingShared.
  ///
  /// In fr, this message translates to:
  /// **'Rien de partagé'**
  String get nothingShared;

  /// No description provided for @archivedChats.
  ///
  /// In fr, this message translates to:
  /// **'Archivées ({count})'**
  String archivedChats(int count);

  /// No description provided for @liveNow.
  ///
  /// In fr, this message translates to:
  /// **'En direct'**
  String get liveNow;

  /// No description provided for @startLive.
  ///
  /// In fr, this message translates to:
  /// **'Lancer un direct'**
  String get startLive;

  /// No description provided for @liveSetupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau direct'**
  String get liveSetupTitle;

  /// No description provided for @liveVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get liveVideo;

  /// No description provided for @liveAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio'**
  String get liveAudio;

  /// No description provided for @liveTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Titre (facultatif)'**
  String get liveTitleHint;

  /// No description provided for @liveAudience.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 connexion sera prévenue} other{{count} connexions seront prévenues}}, selon votre confidentialité des statuts.'**
  String liveAudience(int count);

  /// No description provided for @liveNoAudience.
  ///
  /// In fr, this message translates to:
  /// **'Personne ne recevrait ce direct : ajoutez une connexion ou changez la confidentialité des statuts.'**
  String get liveNoAudience;

  /// No description provided for @liveEncrypted.
  ///
  /// In fr, this message translates to:
  /// **'Chiffré de bout en bout. Rien n’est enregistré.'**
  String get liveEncrypted;

  /// No description provided for @liveStartAction.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer le direct'**
  String get liveStartAction;

  /// No description provided for @liveBadge.
  ///
  /// In fr, this message translates to:
  /// **'EN DIRECT'**
  String get liveBadge;

  /// No description provided for @liveViewers.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun spectateur} =1{1 spectateur} other{{count} spectateurs}}'**
  String liveViewers(int count);

  /// No description provided for @liveCommentHint.
  ///
  /// In fr, this message translates to:
  /// **'Commenter…'**
  String get liveCommentHint;

  /// No description provided for @liveSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le commentaire'**
  String get liveSend;

  /// No description provided for @liveHeart.
  ///
  /// In fr, this message translates to:
  /// **'J’aime'**
  String get liveHeart;

  /// No description provided for @liveEndTitle.
  ///
  /// In fr, this message translates to:
  /// **'Terminer le direct ?'**
  String get liveEndTitle;

  /// No description provided for @liveEndBody.
  ///
  /// In fr, this message translates to:
  /// **'Tous les spectateurs seront déconnectés.'**
  String get liveEndBody;

  /// No description provided for @liveEndAction.
  ///
  /// In fr, this message translates to:
  /// **'Terminer le direct'**
  String get liveEndAction;

  /// No description provided for @liveLeave.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le direct'**
  String get liveLeave;

  /// No description provided for @liveEnded.
  ///
  /// In fr, this message translates to:
  /// **'Le direct est terminé'**
  String get liveEnded;

  /// No description provided for @liveInterrupted.
  ///
  /// In fr, this message translates to:
  /// **'Direct interrompu, en attente…'**
  String get liveInterrupted;

  /// No description provided for @liveConnecting.
  ///
  /// In fr, this message translates to:
  /// **'Connexion…'**
  String get liveConnecting;

  /// No description provided for @liveOff.
  ///
  /// In fr, this message translates to:
  /// **'Les directs ne sont pas disponibles pour le moment'**
  String get liveOff;

  /// No description provided for @liveFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d’ouvrir le direct.'**
  String get liveFailed;

  /// No description provided for @liveMediaRefused.
  ///
  /// In fr, this message translates to:
  /// **'Micro ou caméra non autorisés.'**
  String get liveMediaRefused;

  /// No description provided for @liveUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Le son et l’image ne peuvent pas être lus sur cet appareil.'**
  String get liveUnreadable;

  /// No description provided for @liveStarted.
  ///
  /// In fr, this message translates to:
  /// **'{name} est en direct'**
  String liveStarted(String name);

  /// No description provided for @liveWatch.
  ///
  /// In fr, this message translates to:
  /// **'Regarder'**
  String get liveWatch;

  /// No description provided for @liveAsk.
  ///
  /// In fr, this message translates to:
  /// **'Demander à rejoindre'**
  String get liveAsk;

  /// No description provided for @liveAskBody.
  ///
  /// In fr, this message translates to:
  /// **'Les autres spectateurs vous verront et vous entendront.'**
  String get liveAskBody;

  /// No description provided for @liveAskBodyVoice.
  ///
  /// In fr, this message translates to:
  /// **'Les autres spectateurs vous entendront.'**
  String get liveAskBodyVoice;

  /// No description provided for @liveAskCamera.
  ///
  /// In fr, this message translates to:
  /// **'Avec la caméra'**
  String get liveAskCamera;

  /// No description provided for @liveAskVoice.
  ///
  /// In fr, this message translates to:
  /// **'Voix seulement'**
  String get liveAskVoice;

  /// No description provided for @liveAskCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la demande'**
  String get liveAskCancel;

  /// No description provided for @liveAsked.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée'**
  String get liveAsked;

  /// No description provided for @liveWants.
  ///
  /// In fr, this message translates to:
  /// **'{name} demande à rejoindre'**
  String liveWants(String name);

  /// No description provided for @liveWantsVoice.
  ///
  /// In fr, this message translates to:
  /// **'{name} demande à parler'**
  String liveWantsVoice(String name);

  /// No description provided for @liveRefused.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande n’a pas été acceptée.'**
  String get liveRefused;

  /// No description provided for @liveStageFull.
  ///
  /// In fr, this message translates to:
  /// **'Scène complète'**
  String get liveStageFull;

  /// No description provided for @liveRemoveGuest.
  ///
  /// In fr, this message translates to:
  /// **'Retirer {name} du direct'**
  String liveRemoveGuest(String name);

  /// No description provided for @liveStepDown.
  ///
  /// In fr, this message translates to:
  /// **'Quitter la scène'**
  String get liveStepDown;

  /// No description provided for @premiumActiveUntil.
  ///
  /// In fr, this message translates to:
  /// **'Premium actif jusqu’au {date}'**
  String premiumActiveUntil(String date);

  /// No description provided for @premiumMonths.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 mois} other{{count} mois}}'**
  String premiumMonths(int count);

  /// No description provided for @payAmount.
  ///
  /// In fr, this message translates to:
  /// **'Payer {amount}'**
  String payAmount(String amount);

  /// No description provided for @payMethod.
  ///
  /// In fr, this message translates to:
  /// **'Moyen de paiement'**
  String get payMethod;

  /// No description provided for @payCard.
  ///
  /// In fr, this message translates to:
  /// **'Carte bancaire'**
  String get payCard;

  /// No description provided for @payNote.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement se fait sur la page de Plop Plop : GudVib ne voit jamais votre numéro de carte ou de compte.'**
  String get payNote;

  /// No description provided for @payCardNote.
  ///
  /// In fr, this message translates to:
  /// **'La carte est débitée en dollars américains, au taux de Plop Plop.'**
  String get payCardNote;

  /// No description provided for @payPending.
  ///
  /// In fr, this message translates to:
  /// **'Paiement en attente'**
  String get payPending;

  /// No description provided for @payCheck.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get payCheck;

  /// No description provided for @payConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Paiement confirmé. Merci.'**
  String get payConfirmed;

  /// No description provided for @payNotYet.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’est pas encore confirmé.'**
  String get payNotYet;

  /// No description provided for @payFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas pu être ouvert. Réessayez.'**
  String get payFailed;

  /// No description provided for @statusDays.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{24 h} other{{count} jours}}'**
  String statusDays(int count);

  /// No description provided for @premiumYear.
  ///
  /// In fr, this message translates to:
  /// **'1 an'**
  String get premiumYear;

  /// No description provided for @administration.
  ///
  /// In fr, this message translates to:
  /// **'Administration'**
  String get administration;

  /// No description provided for @giftCode.
  ///
  /// In fr, this message translates to:
  /// **'Code cadeau'**
  String get giftCode;

  /// No description provided for @giftHave.
  ///
  /// In fr, this message translates to:
  /// **'J’ai un code cadeau'**
  String get giftHave;

  /// No description provided for @giftUse.
  ///
  /// In fr, this message translates to:
  /// **'Activer'**
  String get giftUse;

  /// No description provided for @giftDone.
  ///
  /// In fr, this message translates to:
  /// **'Code accepté, Premium est activé.'**
  String get giftDone;

  /// No description provided for @giftInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Ce code n’existe pas ou n’est plus valable.'**
  String get giftInvalid;

  /// No description provided for @giftUsed.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà utilisé ce code.'**
  String get giftUsed;

  /// No description provided for @lastSeenToday.
  ///
  /// In fr, this message translates to:
  /// **'Vu aujourd’hui à {time}'**
  String lastSeenToday(String time);

  /// No description provided for @lastSeenYesterday.
  ///
  /// In fr, this message translates to:
  /// **'Vu hier à {time}'**
  String lastSeenYesterday(String time);

  /// No description provided for @lastSeenOn.
  ///
  /// In fr, this message translates to:
  /// **'Vu le {date}'**
  String lastSeenOn(String date);

  /// No description provided for @presenceHint.
  ///
  /// In fr, this message translates to:
  /// **'« Contacts » désigne vos connexions. Si vous la masquez à tous, vous ne verrez plus celle des autres.'**
  String get presenceHint;

  /// No description provided for @waitingNetwork.
  ///
  /// In fr, this message translates to:
  /// **'En attente du réseau…'**
  String get waitingNetwork;

  /// No description provided for @searchContactsSection.
  ///
  /// In fr, this message translates to:
  /// **'Mes contacts'**
  String get searchContactsSection;

  /// No description provided for @searchMyChannelsSection.
  ///
  /// In fr, this message translates to:
  /// **'Mes canaux'**
  String get searchMyChannelsSection;

  /// No description provided for @searchGlobalSection.
  ///
  /// In fr, this message translates to:
  /// **'Recherche globale'**
  String get searchGlobalSection;

  /// No description provided for @peopleChosen.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Personne choisie : aucune} =1{1 personne choisie} other{{count} personnes choisies}}'**
  String peopleChosen(int count);

  /// No description provided for @noContactsToChoose.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez d’abord des contacts avec la recherche.'**
  String get noContactsToChoose;

  /// No description provided for @crop.
  ///
  /// In fr, this message translates to:
  /// **'Recadrer'**
  String get crop;

  /// No description provided for @done.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get done;

  /// No description provided for @groupDescriptionAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une description'**
  String get groupDescriptionAdd;

  /// No description provided for @renameChannel.
  ///
  /// In fr, this message translates to:
  /// **'Renommer le canal'**
  String get renameChannel;

  /// No description provided for @channelPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo du canal'**
  String get channelPhoto;

  /// No description provided for @requestReceived.
  ///
  /// In fr, this message translates to:
  /// **'{username} vous demande de vous connecter'**
  String requestReceived(String username);

  /// No description provided for @profile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profile;

  /// No description provided for @awayPeer.
  ///
  /// In fr, this message translates to:
  /// **'{name} n’est pas connecté à GudVib. Vos messages partiront dès son retour.'**
  String awayPeer(String name);

  /// No description provided for @awayGroup.
  ///
  /// In fr, this message translates to:
  /// **'Aucun autre membre n’est connecté. Vos messages partiront dès que possible.'**
  String get awayGroup;

  /// No description provided for @preparingPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Préparation de la photo…'**
  String get preparingPhoto;

  /// No description provided for @cameraDenied.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez l’appareil photo pour GudVib dans les réglages du téléphone.'**
  String get cameraDenied;

  /// No description provided for @galleryAlbums.
  ///
  /// In fr, this message translates to:
  /// **'Albums'**
  String get galleryAlbums;

  /// No description provided for @payGourdesNote.
  ///
  /// In fr, this message translates to:
  /// **'MonCash, NatCash et Kashpaw débitent en gourdes, au taux du jour.'**
  String get payGourdesNote;

  /// No description provided for @emojiNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun émoji trouvé'**
  String get emojiNone;

  /// No description provided for @emojiRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récents'**
  String get emojiRecent;

  /// No description provided for @emojiSmileys.
  ///
  /// In fr, this message translates to:
  /// **'Visages'**
  String get emojiSmileys;

  /// No description provided for @emojiPeople.
  ///
  /// In fr, this message translates to:
  /// **'Personnes'**
  String get emojiPeople;

  /// No description provided for @emojiAnimals.
  ///
  /// In fr, this message translates to:
  /// **'Animaux et nature'**
  String get emojiAnimals;

  /// No description provided for @emojiFood.
  ///
  /// In fr, this message translates to:
  /// **'Nourriture'**
  String get emojiFood;

  /// No description provided for @emojiTravel.
  ///
  /// In fr, this message translates to:
  /// **'Voyages'**
  String get emojiTravel;

  /// No description provided for @emojiActivities.
  ///
  /// In fr, this message translates to:
  /// **'Activités'**
  String get emojiActivities;

  /// No description provided for @emojiObjects.
  ///
  /// In fr, this message translates to:
  /// **'Objets'**
  String get emojiObjects;

  /// No description provided for @emojiSymbols.
  ///
  /// In fr, this message translates to:
  /// **'Symboles'**
  String get emojiSymbols;

  /// No description provided for @emojiFlags.
  ///
  /// In fr, this message translates to:
  /// **'Drapeaux'**
  String get emojiFlags;

  /// No description provided for @emojiMore.
  ///
  /// In fr, this message translates to:
  /// **'Autre émoji'**
  String get emojiMore;

  /// No description provided for @livePremium.
  ///
  /// In fr, this message translates to:
  /// **'Seuls les abonnés GudVib Premium peuvent lancer un direct. Tout le monde peut les regarder.'**
  String get livePremium;

  /// No description provided for @statusShared.
  ///
  /// In fr, this message translates to:
  /// **'{name} a repartagé votre statut'**
  String statusShared(String name);

  /// No description provided for @backgroundReceive.
  ///
  /// In fr, this message translates to:
  /// **'Maintenir l’application active'**
  String get backgroundReceive;

  /// No description provided for @backgroundAllowed.
  ///
  /// In fr, this message translates to:
  /// **'Autorisé : le téléphone ne met pas GudVib en veille.'**
  String get backgroundAllowed;

  /// No description provided for @backgroundAsk.
  ///
  /// In fr, this message translates to:
  /// **'Le téléphone peut mettre GudVib en veille et retenir les notifications. Touchez pour l’autoriser.'**
  String get backgroundAsk;

  /// No description provided for @backgroundWhy.
  ///
  /// In fr, this message translates to:
  /// **'Pour que les messages et les appels arrivent même application fermée, autorisez GudVib à rester actif. Sur certains téléphones (Tecno, Infinix, itel, Xiaomi…), activez aussi « Démarrage automatique » dans les réglages du téléphone.'**
  String get backgroundWhy;

  /// No description provided for @backgroundAllow.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser'**
  String get backgroundAllow;

  /// No description provided for @backgroundLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get backgroundLater;

  /// No description provided for @suggestions.
  ///
  /// In fr, this message translates to:
  /// **'Suggestions'**
  String get suggestions;

  /// No description provided for @suggestionsNone.
  ///
  /// In fr, this message translates to:
  /// **'Personne de votre répertoire à proposer pour le moment.'**
  String get suggestionsNone;

  /// No description provided for @phonebookTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retrouvez vos proches'**
  String get phonebookTitle;

  /// No description provided for @phonebookWhy.
  ///
  /// In fr, this message translates to:
  /// **'GudVib compare les numéros de votre répertoire avec ceux des comptes. Seules des empreintes illisibles sont gardées, ni noms ni numéros, et vous pouvez arrêter quand vous voulez.'**
  String get phonebookWhy;

  /// No description provided for @phonebookAllow.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser mon répertoire'**
  String get phonebookAllow;

  /// No description provided for @phonebookRefused.
  ///
  /// In fr, this message translates to:
  /// **'Accès au répertoire refusé. Vous pouvez l’autoriser dans les réglages du téléphone.'**
  String get phonebookRefused;

  /// No description provided for @phonebookStop.
  ///
  /// In fr, this message translates to:
  /// **'Ne plus utiliser mon répertoire'**
  String get phonebookStop;

  /// No description provided for @phonebookAddNumber.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez votre numéro pour que vos proches vous trouvent aussi'**
  String get phonebookAddNumber;

  /// No description provided for @connect.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get connect;

  /// No description provided for @nearby.
  ///
  /// In fr, this message translates to:
  /// **'À proximité'**
  String get nearby;

  /// No description provided for @nearbyWhy.
  ///
  /// In fr, this message translates to:
  /// **'Cherchez autour de vous : dès lors, les personnes proches peuvent vous trouver. Elles voient votre nom et que vous êtes à moins de 1 ou 5 km, jamais votre position exacte. Réglage dans Confidentialité.'**
  String get nearbyWhy;

  /// No description provided for @nearbyNoPhone.
  ///
  /// In fr, this message translates to:
  /// **'Cette fonction demande un téléphone avec localisation.'**
  String get nearbyNoPhone;

  /// No description provided for @nearbySearch.
  ///
  /// In fr, this message translates to:
  /// **'Chercher autour de moi'**
  String get nearbySearch;

  /// No description provided for @nearbyAgain.
  ///
  /// In fr, this message translates to:
  /// **'Chercher à nouveau'**
  String get nearbyAgain;

  /// No description provided for @nearbyNone.
  ///
  /// In fr, this message translates to:
  /// **'Personne à proximité pour le moment.'**
  String get nearbyNone;

  /// No description provided for @positionRefused.
  ///
  /// In fr, this message translates to:
  /// **'Accès à la position refusé. Vous pouvez l’autoriser dans les réglages du téléphone.'**
  String get positionRefused;

  /// No description provided for @positionOff.
  ///
  /// In fr, this message translates to:
  /// **'Activez la localisation du téléphone, puis réessayez.'**
  String get positionOff;

  /// No description provided for @positionUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Position introuvable pour le moment. Réessayez près d’une fenêtre ou dehors.'**
  String get positionUnknown;

  /// No description provided for @position.
  ///
  /// In fr, this message translates to:
  /// **'Position'**
  String get position;

  /// No description provided for @positionSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma position'**
  String get positionSend;

  /// No description provided for @positionMap.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la carte'**
  String get positionMap;

  /// No description provided for @nearbyWithin.
  ///
  /// In fr, this message translates to:
  /// **'à moins de {km} km'**
  String nearbyWithin(int km);

  /// No description provided for @tickWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente du réseau'**
  String get tickWaiting;

  /// No description provided for @tickSent.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé'**
  String get tickSent;

  /// No description provided for @tickDelivered.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get tickDelivered;

  /// No description provided for @tickRead.
  ///
  /// In fr, this message translates to:
  /// **'Lu'**
  String get tickRead;

  /// No description provided for @dataNetworkSpace.
  ///
  /// In fr, this message translates to:
  /// **'Réseau et espace'**
  String get dataNetworkSpace;

  /// No description provided for @spaceUsed.
  ///
  /// In fr, this message translates to:
  /// **'Espace utilisé'**
  String get spaceUsed;

  /// No description provided for @dataUsed.
  ///
  /// In fr, this message translates to:
  /// **'Données utilisées'**
  String get dataUsed;

  /// No description provided for @mediaPlace.
  ///
  /// In fr, this message translates to:
  /// **'Emplacement des médias'**
  String get mediaPlace;

  /// No description provided for @placePhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get placePhone;

  /// No description provided for @placeCard.
  ///
  /// In fr, this message translates to:
  /// **'Carte SD'**
  String get placeCard;

  /// No description provided for @noCard.
  ///
  /// In fr, this message translates to:
  /// **'Aucune carte SD détectée dans ce téléphone.'**
  String get noCard;

  /// No description provided for @mediaPlaceHint.
  ///
  /// In fr, this message translates to:
  /// **'Le dossier GudVib de vos fichiers : photos, vidéos, documents et messages vocaux. Les messages restent dans le téléphone.'**
  String get mediaPlaceHint;

  /// No description provided for @mediaMoving.
  ///
  /// In fr, this message translates to:
  /// **'Déplacement des fichiers…'**
  String get mediaMoving;

  /// No description provided for @autoDownloadTitle.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement automatique'**
  String get autoDownloadTitle;

  /// No description provided for @onMobile.
  ///
  /// In fr, this message translates to:
  /// **'Avec les données mobiles'**
  String get onMobile;

  /// No description provided for @onWifi.
  ///
  /// In fr, this message translates to:
  /// **'En Wi-Fi'**
  String get onWifi;

  /// No description provided for @onRoaming.
  ///
  /// In fr, this message translates to:
  /// **'En itinérance'**
  String get onRoaming;

  /// No description provided for @autoDownloadReset.
  ///
  /// In fr, this message translates to:
  /// **'Rétablir les réglages d’origine'**
  String get autoDownloadReset;

  /// No description provided for @rulePhotos.
  ///
  /// In fr, this message translates to:
  /// **'Photos'**
  String get rulePhotos;

  /// No description provided for @ruleVideos.
  ///
  /// In fr, this message translates to:
  /// **'Vidéos'**
  String get ruleVideos;

  /// No description provided for @ruleFiles.
  ///
  /// In fr, this message translates to:
  /// **'Documents'**
  String get ruleFiles;

  /// No description provided for @ruleMax.
  ///
  /// In fr, this message translates to:
  /// **'Taille maximale des vidéos et documents'**
  String get ruleMax;

  /// No description provided for @ruleMaxVideo.
  ///
  /// In fr, this message translates to:
  /// **'Taille maximale des vidéos'**
  String get ruleMaxVideo;

  /// No description provided for @ruleOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get ruleOff;

  /// No description provided for @ruleNothing.
  ///
  /// In fr, this message translates to:
  /// **'Rien'**
  String get ruleNothing;

  /// No description provided for @galleryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Afficher dans la galerie'**
  String get galleryTitle;

  /// No description provided for @galleryHint.
  ///
  /// In fr, this message translates to:
  /// **'Tout est rangé dans le dossier GudVib de vos fichiers. Ce réglage décide ce que la galerie affiche. Les messages éphémères ou protégés n’y vont jamais.'**
  String get galleryHint;

  /// No description provided for @streamTitle.
  ///
  /// In fr, this message translates to:
  /// **'Lire les vidéos pendant le téléchargement'**
  String get streamTitle;

  /// No description provided for @streamHint.
  ///
  /// In fr, this message translates to:
  /// **'La lecture commence sans attendre la fin du fichier.'**
  String get streamHint;

  /// No description provided for @callsData.
  ///
  /// In fr, this message translates to:
  /// **'Économiser les données des appels'**
  String get callsData;

  /// No description provided for @saverNever.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get saverNever;

  /// No description provided for @saverRoaming.
  ///
  /// In fr, this message translates to:
  /// **'En itinérance'**
  String get saverRoaming;

  /// No description provided for @saverMobile.
  ///
  /// In fr, this message translates to:
  /// **'Sur données mobiles'**
  String get saverMobile;

  /// No description provided for @saverAlways.
  ///
  /// In fr, this message translates to:
  /// **'Toujours'**
  String get saverAlways;

  /// No description provided for @saverHint.
  ///
  /// In fr, this message translates to:
  /// **'Le son et l’image que vous envoyez sont plus petits.'**
  String get saverHint;

  /// No description provided for @sizeMb.
  ///
  /// In fr, this message translates to:
  /// **'{n} Mo'**
  String sizeMb(int n);

  /// No description provided for @positionMine.
  ///
  /// In fr, this message translates to:
  /// **'Ma position'**
  String get positionMine;

  /// No description provided for @positionAdjust.
  ///
  /// In fr, this message translates to:
  /// **'Déplacez la carte pour ajuster le point.'**
  String get positionAdjust;

  /// No description provided for @positionExternal.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir dans Google Maps'**
  String get positionExternal;

  /// No description provided for @groupMember.
  ///
  /// In fr, this message translates to:
  /// **'Membre'**
  String get groupMember;

  /// No description provided for @groupAdminUsername.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo d’un membre'**
  String get groupAdminUsername;

  /// No description provided for @changeWallpaper.
  ///
  /// In fr, this message translates to:
  /// **'Changer le fond d’écran'**
  String get changeWallpaper;

  /// No description provided for @colorThemes.
  ///
  /// In fr, this message translates to:
  /// **'Thèmes de couleur'**
  String get colorThemes;

  /// No description provided for @themeNumber.
  ///
  /// In fr, this message translates to:
  /// **'Thème {n}'**
  String themeNumber(int n);

  /// No description provided for @nightSwitch.
  ///
  /// In fr, this message translates to:
  /// **'Mode nuit'**
  String get nightSwitch;

  /// No description provided for @autoNight.
  ///
  /// In fr, this message translates to:
  /// **'Mode nuit automatique'**
  String get autoNight;

  /// No description provided for @autoNightHint.
  ///
  /// In fr, this message translates to:
  /// **'Suit le réglage du téléphone'**
  String get autoNightHint;

  /// No description provided for @bubbleCorners.
  ///
  /// In fr, this message translates to:
  /// **'Coins des messages'**
  String get bubbleCorners;

  /// No description provided for @listView.
  ///
  /// In fr, this message translates to:
  /// **'Vue de la liste des discussions'**
  String get listView;

  /// No description provided for @twoLines.
  ///
  /// In fr, this message translates to:
  /// **'Deux lignes'**
  String get twoLines;

  /// No description provided for @threeLines.
  ///
  /// In fr, this message translates to:
  /// **'Trois lignes'**
  String get threeLines;

  /// No description provided for @previewName.
  ///
  /// In fr, this message translates to:
  /// **'Nadia'**
  String get previewName;

  /// No description provided for @previewHello.
  ///
  /// In fr, this message translates to:
  /// **'Salut ! 👋'**
  String get previewHello;

  /// No description provided for @previewQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Tu sais quelle heure il est ?'**
  String get previewQuestion;

  /// No description provided for @previewAnswer.
  ///
  /// In fr, this message translates to:
  /// **'C’est le matin à Tokyo 😎'**
  String get previewAnswer;

  /// No description provided for @swipeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Geste de glissement sur la liste'**
  String get swipeTitle;

  /// No description provided for @swipeHint.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez ce qui se passe quand vous glissez une discussion vers la gauche.'**
  String get swipeHint;

  /// No description provided for @swipeNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune action'**
  String get swipeNone;

  /// No description provided for @ownBrowser.
  ///
  /// In fr, this message translates to:
  /// **'Navigateur intégré'**
  String get ownBrowser;

  /// No description provided for @ownBrowserHint.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les liens dans GudVib'**
  String get ownBrowserHint;

  /// No description provided for @mediaSounds.
  ///
  /// In fr, this message translates to:
  /// **'Médias et sons'**
  String get mediaSounds;

  /// No description provided for @tapForNext.
  ///
  /// In fr, this message translates to:
  /// **'Toucher le bord pour le média suivant'**
  String get tapForNext;

  /// No description provided for @tapForNextHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez le côté d’une photo pour passer à la précédente ou à la suivante.'**
  String get tapForNextHint;

  /// No description provided for @raiseToListen.
  ///
  /// In fr, this message translates to:
  /// **'Approcher de l’oreille pour écouter'**
  String get raiseToListen;

  /// No description provided for @raiseToListenHint.
  ///
  /// In fr, this message translates to:
  /// **'Le vocal en lecture passe dans l’écouteur quand le téléphone est à l’oreille.'**
  String get raiseToListenHint;

  /// No description provided for @raiseToTalk.
  ///
  /// In fr, this message translates to:
  /// **'Porter à l’oreille pour parler'**
  String get raiseToTalk;

  /// No description provided for @raiseToTalkHint.
  ///
  /// In fr, this message translates to:
  /// **'Dans une discussion, un vocal s’enregistre quand le téléphone est à l’oreille.'**
  String get raiseToTalkHint;

  /// No description provided for @pauseForRecording.
  ///
  /// In fr, this message translates to:
  /// **'Couper la musique pendant l’enregistrement'**
  String get pauseForRecording;

  /// No description provided for @pauseForVoice.
  ///
  /// In fr, this message translates to:
  /// **'Couper la musique pendant l’écoute d’un vocal'**
  String get pauseForVoice;

  /// No description provided for @microphone.
  ///
  /// In fr, this message translates to:
  /// **'Micro des messages vocaux'**
  String get microphone;

  /// No description provided for @microphoneAuto.
  ///
  /// In fr, this message translates to:
  /// **'Automatique'**
  String get microphoneAuto;

  /// No description provided for @otherSettings.
  ///
  /// In fr, this message translates to:
  /// **'Autres réglages'**
  String get otherSettings;

  /// No description provided for @distanceUnits.
  ///
  /// In fr, this message translates to:
  /// **'Unités de distance'**
  String get distanceUnits;

  /// No description provided for @unitsAuto.
  ///
  /// In fr, this message translates to:
  /// **'Automatique'**
  String get unitsAuto;

  /// No description provided for @unitsKm.
  ///
  /// In fr, this message translates to:
  /// **'Kilomètres'**
  String get unitsKm;

  /// No description provided for @unitsMiles.
  ///
  /// In fr, this message translates to:
  /// **'Miles'**
  String get unitsMiles;

  /// No description provided for @nearbyWithinMiles.
  ///
  /// In fr, this message translates to:
  /// **'à moins de {miles} mi'**
  String nearbyWithinMiles(String miles);

  /// No description provided for @previousMedia.
  ///
  /// In fr, this message translates to:
  /// **'Média précédent'**
  String get previousMedia;

  /// No description provided for @nextMedia.
  ///
  /// In fr, this message translates to:
  /// **'Média suivant'**
  String get nextMedia;

  /// No description provided for @swipePin.
  ///
  /// In fr, this message translates to:
  /// **'Épingler'**
  String get swipePin;

  /// No description provided for @swipeUnpin.
  ///
  /// In fr, this message translates to:
  /// **'Détacher'**
  String get swipeUnpin;

  /// No description provided for @swipeMute.
  ///
  /// In fr, this message translates to:
  /// **'Sourdine'**
  String get swipeMute;

  /// No description provided for @swipeUnmute.
  ///
  /// In fr, this message translates to:
  /// **'Son activé'**
  String get swipeUnmute;

  /// No description provided for @swipeClear.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get swipeClear;

  /// No description provided for @nameColour.
  ///
  /// In fr, this message translates to:
  /// **'Couleur de mon nom'**
  String get nameColour;

  /// No description provided for @nameColourHint.
  ///
  /// In fr, this message translates to:
  /// **'Les autres la voient quand vous écrivez dans un groupe.'**
  String get nameColourHint;

  /// No description provided for @colourNumber.
  ///
  /// In fr, this message translates to:
  /// **'Couleur {n}'**
  String colourNumber(int n);

  /// No description provided for @adultOnly.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux adultes (18+)'**
  String get adultOnly;

  /// No description provided for @adultOnlyHint.
  ///
  /// In fr, this message translates to:
  /// **'N\'apparaît dans la recherche que chez ceux qui demandent ce contenu.'**
  String get adultOnlyHint;

  /// No description provided for @adultRefused.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux adultes.'**
  String get adultRefused;

  /// No description provided for @showAdult.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le contenu 18+'**
  String get showAdult;

  /// No description provided for @showAdultHint.
  ///
  /// In fr, this message translates to:
  /// **'Canaux et groupes 18+ dans la recherche. Demande une date de naissance de 18 ans ou plus.'**
  String get showAdultHint;

  /// No description provided for @directShare.
  ///
  /// In fr, this message translates to:
  /// **'Partage direct'**
  String get directShare;

  /// No description provided for @directShareHint.
  ///
  /// In fr, this message translates to:
  /// **'Vos discussions récentes apparaissent dans le menu Partager du téléphone. Aucune si l\'application est protégée par un code ou porte une icône discrète.'**
  String get directShareHint;

  /// No description provided for @shareTo.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer à'**
  String get shareTo;

  /// No description provided for @shareMessage.
  ///
  /// In fr, this message translates to:
  /// **'Message'**
  String get shareMessage;

  /// No description provided for @shareMissed.
  ///
  /// In fr, this message translates to:
  /// **'Certains éléments n\'ont pas pu être lus.'**
  String get shareMissed;

  /// No description provided for @shareSomeFailed.
  ///
  /// In fr, this message translates to:
  /// **'Tout n\'a pas pu être envoyé.'**
  String get shareSomeFailed;

  /// No description provided for @notifScreenTitle.
  ///
  /// In fr, this message translates to:
  /// **'Notifications et sons'**
  String get notifScreenTitle;

  /// No description provided for @notifFrom.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les notifications de'**
  String get notifFrom;

  /// No description provided for @allAccounts.
  ///
  /// In fr, this message translates to:
  /// **'Tous les comptes'**
  String get allAccounts;

  /// No description provided for @allAccountsHint.
  ///
  /// In fr, this message translates to:
  /// **'Désactivez pour ne recevoir que les notifications du compte que vous utilisez.'**
  String get allAccountsHint;

  /// No description provided for @notifFor.
  ///
  /// In fr, this message translates to:
  /// **'Notifications pour les échanges'**
  String get notifFor;

  /// No description provided for @privateChats.
  ///
  /// In fr, this message translates to:
  /// **'Discussions privées'**
  String get privateChats;

  /// No description provided for @channelsKind.
  ///
  /// In fr, this message translates to:
  /// **'Canaux et groupes publics'**
  String get channelsKind;

  /// No description provided for @statusesKind.
  ///
  /// In fr, this message translates to:
  /// **'Statuts'**
  String get statusesKind;

  /// No description provided for @reactionsKind.
  ///
  /// In fr, this message translates to:
  /// **'Réactions'**
  String get reactionsKind;

  /// No description provided for @requestsKind.
  ///
  /// In fr, this message translates to:
  /// **'Demandes de connexion'**
  String get requestsKind;

  /// No description provided for @tapToChange.
  ///
  /// In fr, this message translates to:
  /// **'Touchez pour changer'**
  String get tapToChange;

  /// No description provided for @notifOn.
  ///
  /// In fr, this message translates to:
  /// **'Activées'**
  String get notifOn;

  /// No description provided for @notifOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivées'**
  String get notifOff;

  /// No description provided for @exceptionCount.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 exception} other{{n} exceptions}}'**
  String exceptionCount(int n);

  /// No description provided for @callVibrate.
  ///
  /// In fr, this message translates to:
  /// **'Vibreur'**
  String get callVibrate;

  /// No description provided for @ringtoneLabel.
  ///
  /// In fr, this message translates to:
  /// **'Sonnerie'**
  String get ringtoneLabel;

  /// No description provided for @byDefault.
  ///
  /// In fr, this message translates to:
  /// **'Par défaut'**
  String get byDefault;

  /// No description provided for @vibrateOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get vibrateOff;

  /// No description provided for @counterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Compteur de notifications'**
  String get counterTitle;

  /// No description provided for @counterNote.
  ///
  /// In fr, this message translates to:
  /// **'Le nombre affiché sur l’onglet Discussions.'**
  String get counterNote;

  /// No description provided for @badgeShow.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le compteur'**
  String get badgeShow;

  /// No description provided for @badgeMuted.
  ///
  /// In fr, this message translates to:
  /// **'Inclure les discussions en sourdine'**
  String get badgeMuted;

  /// No description provided for @badgeMessages.
  ///
  /// In fr, this message translates to:
  /// **'Compter les messages non lus'**
  String get badgeMessages;

  /// No description provided for @inAppTitle.
  ///
  /// In fr, this message translates to:
  /// **'Dans l’application'**
  String get inAppTitle;

  /// No description provided for @inAppSounds.
  ///
  /// In fr, this message translates to:
  /// **'Sons dans l’application'**
  String get inAppSounds;

  /// No description provided for @inAppVibrate.
  ///
  /// In fr, this message translates to:
  /// **'Vibrations dans l’application'**
  String get inAppVibrate;

  /// No description provided for @inAppPreview.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu dans l’application'**
  String get inAppPreview;

  /// No description provided for @chatSounds.
  ///
  /// In fr, this message translates to:
  /// **'Sons dans la discussion'**
  String get chatSounds;

  /// No description provided for @inAppBanner.
  ///
  /// In fr, this message translates to:
  /// **'Notifications à l’écran'**
  String get inAppBanner;

  /// No description provided for @inAppBannerHint.
  ///
  /// In fr, this message translates to:
  /// **'Les afficher pendant que vous êtes dans l’application.'**
  String get inAppBannerHint;

  /// No description provided for @eventsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Évènements'**
  String get eventsTitle;

  /// No description provided for @contactJoined.
  ///
  /// In fr, this message translates to:
  /// **'Un contact a rejoint GudVib'**
  String get contactJoined;

  /// No description provided for @contactJoinedHint.
  ///
  /// In fr, this message translates to:
  /// **'Un numéro de vos contacts, si les suggestions sont activées.'**
  String get contactJoinedHint;

  /// No description provided for @pinnedMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages épinglés'**
  String get pinnedMessages;

  /// No description provided for @othersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Autres'**
  String get othersTitle;

  /// No description provided for @repeatNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Répéter les notifications'**
  String get repeatNotifications;

  /// No description provided for @repeatHint.
  ///
  /// In fr, this message translates to:
  /// **'Trois fois au plus, tant qu’un message n’est pas lu et que GudVib reste ouvert.'**
  String get repeatHint;

  /// No description provided for @never.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get never;

  /// No description provided for @minutesCount.
  ///
  /// In fr, this message translates to:
  /// **'{n} min'**
  String minutesCount(int n);

  /// No description provided for @hoursCount.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 heure} other{{n} heures}}'**
  String hoursCount(int n);

  /// No description provided for @resetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser'**
  String get resetTitle;

  /// No description provided for @resetAll.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser toutes les notifications'**
  String get resetAll;

  /// No description provided for @resetAllHint.
  ///
  /// In fr, this message translates to:
  /// **'Annule vos réglages de notifications, y compris les exceptions des discussions, groupes, canaux et statuts.'**
  String get resetAllHint;

  /// No description provided for @resetDone.
  ///
  /// In fr, this message translates to:
  /// **'Notifications réinitialisées'**
  String get resetDone;

  /// No description provided for @exceptionsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Exceptions'**
  String get exceptionsTitle;

  /// No description provided for @noExceptions.
  ///
  /// In fr, this message translates to:
  /// **'Aucune. Ce que vous mettez en sourdine apparaît ici.'**
  String get noExceptions;

  /// No description provided for @sameSoundAsGroups.
  ///
  /// In fr, this message translates to:
  /// **'Le son est celui des groupes.'**
  String get sameSoundAsGroups;

  /// No description provided for @pinNotShared.
  ///
  /// In fr, this message translates to:
  /// **'Épinglé sur ce téléphone seulement : l’envoi a échoué.'**
  String get pinNotShared;

  /// No description provided for @adultAskBirth.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez votre date de naissance pour continuer. Elle reste privée.'**
  String get adultAskBirth;

  /// No description provided for @adultGiveBirth.
  ///
  /// In fr, this message translates to:
  /// **'Indiquer ma date'**
  String get adultGiveBirth;

  /// No description provided for @adultWarningTitle.
  ///
  /// In fr, this message translates to:
  /// **'Contenu pour adultes'**
  String get adultWarningTitle;

  /// No description provided for @adultWarningText.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux 18 ans et plus.'**
  String get adultWarningText;

  /// No description provided for @adultEnter.
  ///
  /// In fr, this message translates to:
  /// **'Entrer'**
  String get adultEnter;

  /// No description provided for @adultBack.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get adultBack;

  /// No description provided for @anonymousOwner.
  ///
  /// In fr, this message translates to:
  /// **'Rester anonyme'**
  String get anonymousOwner;

  /// No description provided for @anonymousOwnerHint.
  ///
  /// In fr, this message translates to:
  /// **'Les autres, administrateurs compris, voient « Admin » à la place de votre nom, sans photo ni pseudo.'**
  String get anonymousOwnerHint;

  /// No description provided for @anonymousNoReply.
  ///
  /// In fr, this message translates to:
  /// **'Un admin anonyme ne reçoit pas de réponse privée.'**
  String get anonymousNoReply;

  /// No description provided for @phoneSounds.
  ///
  /// In fr, this message translates to:
  /// **'Sons du téléphone'**
  String get phoneSounds;

  /// No description provided for @phoneSoundPick.
  ///
  /// In fr, this message translates to:
  /// **'Choisir dans le téléphone'**
  String get phoneSoundPick;

  /// No description provided for @phoneSoundsNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun fichier audio sur ce téléphone.'**
  String get phoneSoundsNone;

  /// No description provided for @phoneSoundsRefused.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez l\'accès aux fichiers audio pour les voir ici.'**
  String get phoneSoundsRefused;

  /// No description provided for @choose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir'**
  String get choose;

  /// No description provided for @premiumLive.
  ///
  /// In fr, this message translates to:
  /// **'Faire des directs'**
  String get premiumLive;

  /// No description provided for @payUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Indisponible pour le moment'**
  String get payUnavailable;

  /// No description provided for @updateNow.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour'**
  String get updateNow;

  /// No description provided for @updateDownloading.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement'**
  String get updateDownloading;

  /// No description provided for @updateInstalling.
  ///
  /// In fr, this message translates to:
  /// **'Installation…'**
  String get updateInstalling;

  /// No description provided for @updateAllow.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez GudVib à installer ses mises à jour, puis touchez à nouveau « Mettre à jour ».'**
  String get updateAllow;

  /// No description provided for @updateFailed.
  ///
  /// In fr, this message translates to:
  /// **'La mise à jour n’a pas pu être installée. Réessayez.'**
  String get updateFailed;

  /// No description provided for @phoneCopyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sur ce téléphone'**
  String get phoneCopyTitle;

  /// No description provided for @phoneCopyExplain.
  ///
  /// In fr, this message translates to:
  /// **'Vos messages et médias sont aussi gardés, chiffrés, dans le dossier Documents/GudVib que l’application crée elle-même. Ils y restent si vous désinstallez GudVib. Ils sont perdus si vous changez de téléphone ou le réinitialisez.'**
  String get phoneCopyExplain;

  /// No description provided for @phoneCopyChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir le dossier'**
  String get phoneCopyChoose;

  /// No description provided for @phoneCopyHint.
  ///
  /// In fr, this message translates to:
  /// **'Après une réinstallation, touchez « Retrouver mes messages » et confirmez ce dossier : Android l’exige.'**
  String get phoneCopyHint;

  /// No description provided for @phoneCopyLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get phoneCopyLater;

  /// No description provided for @phoneCopyFailed.
  ///
  /// In fr, this message translates to:
  /// **'Ce dossier n’a pas pu être utilisé. Choisissez-en un autre.'**
  String get phoneCopyFailed;

  /// No description provided for @noticeMarkRead.
  ///
  /// In fr, this message translates to:
  /// **'Marquer comme lu'**
  String get noticeMarkRead;

  /// No description provided for @noticeDecline.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get noticeDecline;

  /// No description provided for @noticeAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get noticeAnswer;

  /// No description provided for @phoneCopyFound.
  ///
  /// In fr, this message translates to:
  /// **'Une copie de vos messages est restée sur ce téléphone. Pour la retrouver, confirmez le dossier Documents/GudVib : Android l’exige après une réinstallation.'**
  String get phoneCopyFound;

  /// No description provided for @phoneCopyFind.
  ///
  /// In fr, this message translates to:
  /// **'Retrouver mes messages'**
  String get phoneCopyFind;

  /// No description provided for @phoneCopyPick.
  ///
  /// In fr, this message translates to:
  /// **'Vos messages et médias peuvent aussi être gardés, chiffrés, dans un dossier de votre téléphone, qui reste si vous désinstallez GudVib. Cette version d’Android vous demande de choisir ce dossier.'**
  String get phoneCopyPick;

  /// No description provided for @nearbyFindMe.
  ///
  /// In fr, this message translates to:
  /// **'Me trouver à proximité'**
  String get nearbyFindMe;

  /// No description provided for @nearbyFindMeHint.
  ///
  /// In fr, this message translates to:
  /// **'Actif dès que vous cherchez autour de vous : les personnes proches voient votre nom et une distance, jamais votre position exacte.'**
  String get nearbyFindMeHint;

  /// No description provided for @appLockHint.
  ///
  /// In fr, this message translates to:
  /// **'Code PIN et empreinte digitale, pour l’application et les discussions'**
  String get appLockHint;

  /// No description provided for @aboutIntro.
  ///
  /// In fr, this message translates to:
  /// **'GudVib est une messagerie pour écrire, appeler et partager, sans numéro de téléphone : un compte Google et un pseudo suffisent.'**
  String get aboutIntro;

  /// No description provided for @aboutDoes.
  ///
  /// In fr, this message translates to:
  /// **'Ce que vous pouvez faire'**
  String get aboutDoes;

  /// No description provided for @aboutChats.
  ///
  /// In fr, this message translates to:
  /// **'Discussions'**
  String get aboutChats;

  /// No description provided for @aboutChatsText.
  ///
  /// In fr, this message translates to:
  /// **'Messages, photos, vidéos, fichiers et vocaux. Réponses, réactions, messages éphémères et position.'**
  String get aboutChatsText;

  /// No description provided for @aboutGroups.
  ///
  /// In fr, this message translates to:
  /// **'Groupes et canaux'**
  String get aboutGroups;

  /// No description provided for @aboutGroupsText.
  ///
  /// In fr, this message translates to:
  /// **'Des groupes privés ou publics, et des canaux auxquels s’abonner.'**
  String get aboutGroupsText;

  /// No description provided for @aboutStatuses.
  ///
  /// In fr, this message translates to:
  /// **'Statuts et directs'**
  String get aboutStatuses;

  /// No description provided for @aboutStatusesText.
  ///
  /// In fr, this message translates to:
  /// **'Des statuts qui disparaissent, en texte, photo ou vidéo, et des directs.'**
  String get aboutStatusesText;

  /// No description provided for @aboutCalls.
  ///
  /// In fr, this message translates to:
  /// **'Appels et réunions'**
  String get aboutCalls;

  /// No description provided for @aboutCallsText.
  ///
  /// In fr, this message translates to:
  /// **'En audio ou en vidéo, à deux ou à plusieurs.'**
  String get aboutCallsText;

  /// No description provided for @aboutPeople.
  ///
  /// In fr, this message translates to:
  /// **'Retrouver ses proches'**
  String get aboutPeople;

  /// No description provided for @aboutPeopleText.
  ///
  /// In fr, this message translates to:
  /// **'Par le nom, le pseudo, l’adresse e-mail ou le numéro, par votre répertoire ou « À proximité ».'**
  String get aboutPeopleText;

  /// No description provided for @aboutPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Vos messages'**
  String get aboutPrivacy;

  /// No description provided for @aboutPrivacyText.
  ///
  /// In fr, this message translates to:
  /// **'Les discussions, les groupes privés, les appels et les directs sont chiffrés de bout en bout : GudVib ne peut pas les lire. Les groupes publics, les canaux et les comptes officiels ne le sont pas. Aucun système n’est inviolable, et la personne qui reçoit un message peut le copier.\n\nPas de publicité ciblée ni de traceur publicitaire. Vous pouvez verrouiller l’application ou une discussion par un code ou votre empreinte.'**
  String get aboutPrivacyText;

  /// No description provided for @aboutPremiumText.
  ///
  /// In fr, this message translates to:
  /// **'GudVib est gratuit. Premium ajoute : les directs, un badge de vérification, des vidéos jusqu’à 250 Mo, des statuts jusqu’à 7 jours, plus de styles, le broadcast sans limite et plus de 20 canaux et groupes.'**
  String get aboutPremiumText;

  /// No description provided for @aboutHelp.
  ///
  /// In fr, this message translates to:
  /// **'Pour une question, un problème ou une idée, écrivez-nous depuis « Aide & Support », où se trouve aussi la politique de confidentialité.'**
  String get aboutHelp;

  /// No description provided for @aboutSite.
  ///
  /// In fr, this message translates to:
  /// **'Site de GudVib'**
  String get aboutSite;

  /// No description provided for @lockAfter.
  ///
  /// In fr, this message translates to:
  /// **'Demander le code'**
  String get lockAfter;

  /// No description provided for @lockAtOnce.
  ///
  /// In fr, this message translates to:
  /// **'Aussitôt'**
  String get lockAtOnce;

  /// No description provided for @lockMinutes.
  ///
  /// In fr, this message translates to:
  /// **'Après {count} min'**
  String lockMinutes(int count);

  /// No description provided for @lockOneHour.
  ///
  /// In fr, this message translates to:
  /// **'Après 1 heure'**
  String get lockOneHour;

  /// No description provided for @updateCurrent.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà cette version.'**
  String get updateCurrent;

  /// No description provided for @cardTile.
  ///
  /// In fr, this message translates to:
  /// **'Sondage, liste'**
  String get cardTile;

  /// No description provided for @cardNew.
  ///
  /// In fr, this message translates to:
  /// **'Sondage ou liste'**
  String get cardNew;

  /// No description provided for @cardPoll.
  ///
  /// In fr, this message translates to:
  /// **'Sondage'**
  String get cardPoll;

  /// No description provided for @cardTasks.
  ///
  /// In fr, this message translates to:
  /// **'Liste de tâches'**
  String get cardTasks;

  /// No description provided for @cardQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Question'**
  String get cardQuestion;

  /// No description provided for @cardListTitle.
  ///
  /// In fr, this message translates to:
  /// **'Titre de la liste'**
  String get cardListTitle;

  /// No description provided for @cardChoice.
  ///
  /// In fr, this message translates to:
  /// **'Choix {n}'**
  String cardChoice(int n);

  /// No description provided for @cardTask.
  ///
  /// In fr, this message translates to:
  /// **'Tâche {n}'**
  String cardTask(int n);

  /// No description provided for @cardAddChoice.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un choix'**
  String get cardAddChoice;

  /// No description provided for @cardAddTask.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une tâche'**
  String get cardAddTask;

  /// No description provided for @cardSeveral.
  ///
  /// In fr, this message translates to:
  /// **'Plusieurs réponses'**
  String get cardSeveral;

  /// No description provided for @cardOneAnswer.
  ///
  /// In fr, this message translates to:
  /// **'Une seule réponse'**
  String get cardOneAnswer;

  /// No description provided for @cardNeeds.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez une question et au moins deux choix différents.'**
  String get cardNeeds;

  /// No description provided for @cardNeedsTask.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un titre et au moins une tâche.'**
  String get cardNeedsTask;

  /// No description provided for @cardClosed.
  ///
  /// In fr, this message translates to:
  /// **'Clos'**
  String get cardClosed;

  /// No description provided for @cardClose.
  ///
  /// In fr, this message translates to:
  /// **'Clore'**
  String get cardClose;

  /// No description provided for @cardHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get cardHistory;

  /// No description provided for @cardNoHistory.
  ///
  /// In fr, this message translates to:
  /// **'Rien pour le moment.'**
  String get cardNoHistory;

  /// No description provided for @cardVoters.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun vote} =1{1 votant} other{{count} votants}}'**
  String cardVoters(int count);

  /// No description provided for @cardDone.
  ///
  /// In fr, this message translates to:
  /// **'{done} sur {all} faites'**
  String cardDone(int done, int all);

  /// No description provided for @cardYou.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get cardYou;

  /// No description provided for @cardVoted.
  ///
  /// In fr, this message translates to:
  /// **'{who} : a voté {what}'**
  String cardVoted(String who, String what);

  /// No description provided for @cardUnvoted.
  ///
  /// In fr, this message translates to:
  /// **'{who} : a retiré son vote'**
  String cardUnvoted(String who);

  /// No description provided for @cardTicked.
  ///
  /// In fr, this message translates to:
  /// **'{who} : a coché {what}'**
  String cardTicked(String who, String what);

  /// No description provided for @cardUnticked.
  ///
  /// In fr, this message translates to:
  /// **'{who} : a décoché {what}'**
  String cardUnticked(String who, String what);

  /// No description provided for @cardShut.
  ///
  /// In fr, this message translates to:
  /// **'{who} : a clos'**
  String cardShut(String who);

  /// No description provided for @cardChoices.
  ///
  /// In fr, this message translates to:
  /// **'Choix'**
  String get cardChoices;

  /// No description provided for @cardTasksHead.
  ///
  /// In fr, this message translates to:
  /// **'Tâches'**
  String get cardTasksHead;

  /// No description provided for @cardAskHint.
  ///
  /// In fr, this message translates to:
  /// **'Posez votre question'**
  String get cardAskHint;

  /// No description provided for @cardListHint.
  ///
  /// In fr, this message translates to:
  /// **'Par exemple : À apporter'**
  String get cardListHint;

  /// No description provided for @capsuleTile.
  ///
  /// In fr, this message translates to:
  /// **'Capsule'**
  String get capsuleTile;

  /// No description provided for @capsuleTitle.
  ///
  /// In fr, this message translates to:
  /// **'Capsule temporelle'**
  String get capsuleTitle;

  /// No description provided for @capsuleMessage.
  ///
  /// In fr, this message translates to:
  /// **'Message'**
  String get capsuleMessage;

  /// No description provided for @capsuleHint.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez ce qui s’ouvrira plus tard'**
  String get capsuleHint;

  /// No description provided for @capsuleFile.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo, une vidéo ou un fichier'**
  String get capsuleFile;

  /// No description provided for @capsuleWhen.
  ///
  /// In fr, this message translates to:
  /// **'Ouverture'**
  String get capsuleWhen;

  /// No description provided for @capsuleSeal.
  ///
  /// In fr, this message translates to:
  /// **'Sceller et envoyer'**
  String get capsuleSeal;

  /// No description provided for @capsuleEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un message ou ajoutez un fichier.'**
  String get capsuleEmpty;

  /// No description provided for @capsuleFuture.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une date à venir.'**
  String get capsuleFuture;

  /// No description provided for @capsuleLocked.
  ///
  /// In fr, this message translates to:
  /// **'S’ouvrira le {date} à {time}'**
  String capsuleLocked(String date, String time);

  /// No description provided for @capsuleLeft.
  ///
  /// In fr, this message translates to:
  /// **'Dans {left}'**
  String capsuleLeft(String left);

  /// No description provided for @capsuleDays.
  ///
  /// In fr, this message translates to:
  /// **'{d} j {h} h'**
  String capsuleDays(int d, int h);

  /// No description provided for @capsuleHours.
  ///
  /// In fr, this message translates to:
  /// **'{h} h {m} min'**
  String capsuleHours(int h, int m);

  /// No description provided for @capsuleMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{m} min'**
  String capsuleMinutes(int m);

  /// No description provided for @capsuleOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get capsuleOpen;

  /// No description provided for @capsuleCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la capsule'**
  String get capsuleCancel;

  /// No description provided for @capsuleGone.
  ///
  /// In fr, this message translates to:
  /// **'Capsule annulée ou indisponible'**
  String get capsuleGone;

  /// No description provided for @capsuleOpened.
  ///
  /// In fr, this message translates to:
  /// **'Capsule ouverte'**
  String get capsuleOpened;

  /// No description provided for @capsuleReady.
  ///
  /// In fr, this message translates to:
  /// **'Prête à être ouverte'**
  String get capsuleReady;

  /// No description provided for @walletsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Portefeuille du groupe'**
  String get walletsTitle;

  /// No description provided for @walletNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun portefeuille. Créez-en un pour suivre les contributions et les dépenses du groupe.'**
  String get walletNone;

  /// No description provided for @walletNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau portefeuille'**
  String get walletNew;

  /// No description provided for @walletCreate.
  ///
  /// In fr, this message translates to:
  /// **'Créer'**
  String get walletCreate;

  /// No description provided for @walletTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Titre (voyage, caisse, cadeau…)'**
  String get walletTitleHint;

  /// No description provided for @walletNeedsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un titre.'**
  String get walletNeedsTitle;

  /// No description provided for @walletDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Description (facultative)'**
  String get walletDescriptionHint;

  /// No description provided for @walletCurrency.
  ///
  /// In fr, this message translates to:
  /// **'Devise'**
  String get walletCurrency;

  /// No description provided for @walletGoalHint.
  ///
  /// In fr, this message translates to:
  /// **'Objectif (facultatif)'**
  String get walletGoalHint;

  /// No description provided for @walletDeadlineHint.
  ///
  /// In fr, this message translates to:
  /// **'Date limite (facultative)'**
  String get walletDeadlineHint;

  /// No description provided for @walletBadAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant invalide.'**
  String get walletBadAmount;

  /// No description provided for @walletBalance.
  ///
  /// In fr, this message translates to:
  /// **'Solde'**
  String get walletBalance;

  /// No description provided for @walletClosed.
  ///
  /// In fr, this message translates to:
  /// **'Clos'**
  String get walletClosed;

  /// No description provided for @walletConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Encaissé'**
  String get walletConfirmed;

  /// No description provided for @walletSpent.
  ///
  /// In fr, this message translates to:
  /// **'Dépensé'**
  String get walletSpent;

  /// No description provided for @walletPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get walletPending;

  /// No description provided for @walletRejected.
  ///
  /// In fr, this message translates to:
  /// **'Refusée'**
  String get walletRejected;

  /// No description provided for @walletWithdrawn.
  ///
  /// In fr, this message translates to:
  /// **'Retirée'**
  String get walletWithdrawn;

  /// No description provided for @walletGoalOf.
  ///
  /// In fr, this message translates to:
  /// **'Objectif : {sum}'**
  String walletGoalOf(String sum);

  /// No description provided for @walletUntil.
  ///
  /// In fr, this message translates to:
  /// **'Jusqu’au {date}'**
  String walletUntil(String date);

  /// No description provided for @walletNoFunds.
  ///
  /// In fr, this message translates to:
  /// **'GudVib suit les contributions et dépenses ; la plateforme ne détient pas les fonds dans cette version.'**
  String get walletNoFunds;

  /// No description provided for @walletContributions.
  ///
  /// In fr, this message translates to:
  /// **'Contributions'**
  String get walletContributions;

  /// No description provided for @walletExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get walletExpenses;

  /// No description provided for @walletContribute.
  ///
  /// In fr, this message translates to:
  /// **'Contribuer'**
  String get walletContribute;

  /// No description provided for @walletExpense.
  ///
  /// In fr, this message translates to:
  /// **'Dépense'**
  String get walletExpense;

  /// No description provided for @walletDeclare.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer'**
  String get walletDeclare;

  /// No description provided for @walletDeclareHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre contribution reste en attente tant qu’un responsable ne l’a pas confirmée.'**
  String get walletDeclareHint;

  /// No description provided for @walletSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get walletSave;

  /// No description provided for @walletAmountHint.
  ///
  /// In fr, this message translates to:
  /// **'Montant en {currency}'**
  String walletAmountHint(String currency);

  /// No description provided for @walletNoteHint.
  ///
  /// In fr, this message translates to:
  /// **'Note (facultative)'**
  String get walletNoteHint;

  /// No description provided for @walletLabelHint.
  ///
  /// In fr, this message translates to:
  /// **'Pour quoi ?'**
  String get walletLabelHint;

  /// No description provided for @walletNeedsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Dites à quoi sert la dépense.'**
  String get walletNeedsLabel;

  /// No description provided for @walletReceiptAdd.
  ///
  /// In fr, this message translates to:
  /// **'Joindre le reçu (facultatif)'**
  String get walletReceiptAdd;

  /// No description provided for @walletReceiptReady.
  ///
  /// In fr, this message translates to:
  /// **'Reçu joint'**
  String get walletReceiptReady;

  /// No description provided for @walletReceiptHint.
  ///
  /// In fr, this message translates to:
  /// **'Les membres le voient dans la discussion du groupe.'**
  String get walletReceiptHint;

  /// No description provided for @walletReceiptCaption.
  ///
  /// In fr, this message translates to:
  /// **'Reçu : {label}'**
  String walletReceiptCaption(String label);

  /// No description provided for @walletReceiptSee.
  ///
  /// In fr, this message translates to:
  /// **'voir le reçu'**
  String get walletReceiptSee;

  /// No description provided for @walletReceiptGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce reçu n’est pas sur cet appareil.'**
  String get walletReceiptGone;

  /// No description provided for @walletConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la réception'**
  String get walletConfirm;

  /// No description provided for @walletReject.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get walletReject;

  /// No description provided for @walletWithdraw.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get walletWithdraw;

  /// No description provided for @walletVoid.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette dépense'**
  String get walletVoid;

  /// No description provided for @walletVoided.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get walletVoided;

  /// No description provided for @walletVoidSure.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette dépense ? Elle reste visible, barrée.'**
  String get walletVoidSure;

  /// No description provided for @walletClose.
  ///
  /// In fr, this message translates to:
  /// **'Clore le portefeuille'**
  String get walletClose;

  /// No description provided for @walletCloseSure.
  ///
  /// In fr, this message translates to:
  /// **'Clore ce portefeuille ? Plus rien ne pourra y être ajouté.'**
  String get walletCloseSure;

  /// No description provided for @walletJournal.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get walletJournal;

  /// No description provided for @walletDidOpen.
  ///
  /// In fr, this message translates to:
  /// **'a créé le portefeuille'**
  String get walletDidOpen;

  /// No description provided for @walletDidDeclare.
  ///
  /// In fr, this message translates to:
  /// **'a déclaré une contribution'**
  String get walletDidDeclare;

  /// No description provided for @walletDidConfirm.
  ///
  /// In fr, this message translates to:
  /// **'a confirmé une contribution'**
  String get walletDidConfirm;

  /// No description provided for @walletDidReject.
  ///
  /// In fr, this message translates to:
  /// **'a refusé une contribution'**
  String get walletDidReject;

  /// No description provided for @walletDidWithdraw.
  ///
  /// In fr, this message translates to:
  /// **'a retiré sa contribution'**
  String get walletDidWithdraw;

  /// No description provided for @walletDidSpend.
  ///
  /// In fr, this message translates to:
  /// **'a ajouté une dépense'**
  String get walletDidSpend;

  /// No description provided for @walletDidVoid.
  ///
  /// In fr, this message translates to:
  /// **'a annulé une dépense'**
  String get walletDidVoid;

  /// No description provided for @walletDidClose.
  ///
  /// In fr, this message translates to:
  /// **'a clos le portefeuille'**
  String get walletDidClose;

  /// No description provided for @statusWaits.
  ///
  /// In fr, this message translates to:
  /// **'Votre statut partira dès que le réseau reviendra.'**
  String get statusWaits;

  /// No description provided for @unlockTitle.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller GudVib'**
  String get unlockTitle;

  /// No description provided for @unlockHint.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez votre identité'**
  String get unlockHint;

  /// No description provided for @shownOnProfile.
  ///
  /// In fr, this message translates to:
  /// **'Visible sur mon profil'**
  String get shownOnProfile;

  /// No description provided for @hiddenFromProfile.
  ///
  /// In fr, this message translates to:
  /// **'Masqué sur mon profil'**
  String get hiddenFromProfile;

  /// No description provided for @scheduleSend.
  ///
  /// In fr, this message translates to:
  /// **'Programmer l’envoi'**
  String get scheduleSend;

  /// No description provided for @scheduleOnce.
  ///
  /// In fr, this message translates to:
  /// **'Une seule fois'**
  String get scheduleOnce;

  /// No description provided for @scheduleDaily.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour'**
  String get scheduleDaily;

  /// No description provided for @scheduleEvery.
  ///
  /// In fr, this message translates to:
  /// **'Tous les {days} jours'**
  String scheduleEvery(int days);

  /// No description provided for @scheduleRepeating.
  ///
  /// In fr, this message translates to:
  /// **'l’envoi répété'**
  String get scheduleRepeating;

  /// No description provided for @scheduleInPast.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une heure à venir.'**
  String get scheduleInPast;

  /// No description provided for @scheduleFailed.
  ///
  /// In fr, this message translates to:
  /// **'La programmation a échoué. Réessayez.'**
  String get scheduleFailed;

  /// No description provided for @scheduledFor.
  ///
  /// In fr, this message translates to:
  /// **'Programmé pour {when}'**
  String scheduledFor(String when);

  /// No description provided for @scheduledCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun envoi programmé} =1{1 envoi programmé} other{{count} envois programmés}}'**
  String scheduledCount(int count);

  /// No description provided for @scheduleNotSent.
  ///
  /// In fr, this message translates to:
  /// **'Non envoyé'**
  String get scheduleNotSent;

  /// No description provided for @attachment.
  ///
  /// In fr, this message translates to:
  /// **'Pièce jointe'**
  String get attachment;

  /// No description provided for @capsuleTomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Demain'**
  String get capsuleTomorrow;

  /// No description provided for @capsuleInWeek.
  ///
  /// In fr, this message translates to:
  /// **'Dans 1 semaine'**
  String get capsuleInWeek;

  /// No description provided for @capsuleInMonth.
  ///
  /// In fr, this message translates to:
  /// **'Dans 1 mois'**
  String get capsuleInMonth;

  /// No description provided for @capsuleInYear.
  ///
  /// In fr, this message translates to:
  /// **'Dans 1 an'**
  String get capsuleInYear;

  /// No description provided for @scheduleWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente du réseau'**
  String get scheduleWaiting;

  /// No description provided for @scheduleCancelFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d’annuler sans réseau.'**
  String get scheduleCancelFailed;

  /// No description provided for @scheduleThreeAtMost.
  ///
  /// In fr, this message translates to:
  /// **'Jusqu’à 3 médias pour un envoi programmé.'**
  String get scheduleThreeAtMost;

  /// No description provided for @forwardFrequent.
  ///
  /// In fr, this message translates to:
  /// **'Contacts fréquents'**
  String get forwardFrequent;

  /// No description provided for @forwardRecent.
  ///
  /// In fr, this message translates to:
  /// **'Discussions récentes'**
  String get forwardRecent;

  /// No description provided for @deleteSelected.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Supprimer le message ?} other{Supprimer {count} messages ?}}'**
  String deleteSelected(int count);

  /// No description provided for @developedBy.
  ///
  /// In fr, this message translates to:
  /// **'Développé par JC Multimedia Studio'**
  String get developedBy;

  /// No description provided for @soundCredits.
  ///
  /// In fr, this message translates to:
  /// **'Sons de l’application : Canonical Ltd. (CC BY-SA 3.0), Mauricio Duarte (CC BY 4.0).'**
  String get soundCredits;

  /// No description provided for @noticeSummary.
  ///
  /// In fr, this message translates to:
  /// **'{count} conversations'**
  String noticeSummary(int count);

  /// No description provided for @emojiModern.
  ///
  /// In fr, this message translates to:
  /// **'Emojis récents ({size} Mo)'**
  String emojiModern(int size);

  /// No description provided for @emojiModernGet.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger'**
  String get emojiModernGet;

  /// No description provided for @statusSending.
  ///
  /// In fr, this message translates to:
  /// **'Envoi en cours…'**
  String get statusSending;

  /// No description provided for @statusPublished.
  ///
  /// In fr, this message translates to:
  /// **'Statut publié'**
  String get statusPublished;

  /// No description provided for @likeCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{J’aime} =1{1 j’aime} other{{count} j’aime}}'**
  String likeCount(int count);

  /// No description provided for @theirInfo.
  ///
  /// In fr, this message translates to:
  /// **'Informations'**
  String get theirInfo;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'fr', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
