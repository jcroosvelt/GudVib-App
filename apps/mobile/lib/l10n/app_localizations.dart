import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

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
    Locale('fr'),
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
  /// **'La messagerie chiffrée de bout en bout n\'est pas encore disponible dans cette version.'**
  String get chatsEmptyBody;

  /// No description provided for @groupsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun groupe'**
  String get groupsEmptyTitle;

  /// No description provided for @groupsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les groupes ne sont pas encore disponibles dans cette version.'**
  String get groupsEmptyBody;

  /// No description provided for @storiesEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun statut'**
  String get storiesEmptyTitle;

  /// No description provided for @storiesEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les statuts ne sont pas encore disponibles dans cette version.'**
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
  /// **'Profil'**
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
  /// **'Aide'**
  String get menuHelp;

  /// No description provided for @menuReport.
  ///
  /// In fr, this message translates to:
  /// **'Signalement'**
  String get menuReport;

  /// No description provided for @menuAbout.
  ///
  /// In fr, this message translates to:
  /// **'Informations'**
  String get menuAbout;

  /// No description provided for @menuSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion'**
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
  /// **'Serveur'**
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
  /// **'Aucun serveur n\'est configuré pour cette version.'**
  String get serverNotConfigured;

  /// No description provided for @serverOffline.
  ///
  /// In fr, this message translates to:
  /// **'Serveur injoignable. Vérifiez votre connexion.'**
  String get serverOffline;

  /// No description provided for @serverError.
  ///
  /// In fr, this message translates to:
  /// **'Le serveur a renvoyé une erreur.'**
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
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
