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
      'La messagerie chiffrée de bout en bout n\'est pas encore disponible dans cette version.';

  @override
  String get groupsEmptyTitle => 'Aucun groupe';

  @override
  String get groupsEmptyBody =>
      'Les groupes ne sont pas encore disponibles dans cette version.';

  @override
  String get storiesEmptyTitle => 'Aucun statut';

  @override
  String get storiesEmptyBody =>
      'Les statuts ne sont pas encore disponibles dans cette version.';

  @override
  String get callsEmptyTitle => 'Aucun appel';

  @override
  String get callsEmptyBody =>
      'Les appels audio et vidéo ne sont pas encore disponibles dans cette version.';

  @override
  String get menuOpen => 'Ouvrir le menu';

  @override
  String get menuProfile => 'Profil';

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
  String get menuHelp => 'Aide';

  @override
  String get menuReport => 'Signalement';

  @override
  String get menuAbout => 'Informations';

  @override
  String get menuSignOut => 'Déconnexion';

  @override
  String get comingSoon => 'Bientôt disponible';

  @override
  String get tagline => 'Bonnes vibes, bonnes discussions.';

  @override
  String get aboutVersion => 'Version de l\'application';

  @override
  String get aboutServer => 'Serveur';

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
      'Aucun serveur n\'est configuré pour cette version.';

  @override
  String get serverOffline => 'Serveur injoignable. Vérifiez votre connexion.';

  @override
  String get serverError => 'Le serveur a renvoyé une erreur.';

  @override
  String get retry => 'Réessayer';

  @override
  String get licenses => 'Licences open source';

  @override
  String get notFoundTitle => 'Page introuvable';

  @override
  String get backHome => 'Retour à l\'accueil';
}
