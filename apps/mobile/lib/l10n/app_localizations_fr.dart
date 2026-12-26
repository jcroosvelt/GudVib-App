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
  String get stayConnectedBody => 'Appelez vos amis et votre famille';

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
  String get memberSince => 'Membre depuis le 12 janvier 2026';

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
}
