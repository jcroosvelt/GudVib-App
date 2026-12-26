// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tabChats => 'Chats';

  @override
  String get tabGroups => 'Groups';

  @override
  String get tabStories => 'Stories';

  @override
  String get tabCalls => 'Calls';

  @override
  String get chatsEmptyTitle => 'No chats yet';

  @override
  String get chatsEmptyBody =>
      'End-to-end encrypted messaging is not available in this version yet.';

  @override
  String get groupsEmptyTitle => 'No groups yet';

  @override
  String get groupsEmptyBody => 'Groups are not available in this version yet.';

  @override
  String get storiesEmptyTitle => 'No stories yet';

  @override
  String get storiesEmptyBody =>
      'Stories are not available in this version yet.';

  @override
  String get callsEmptyTitle => 'No calls yet';

  @override
  String get callsEmptyBody =>
      'Audio and video calls are not available in this version yet.';

  @override
  String get menuOpen => 'Open menu';

  @override
  String get menuProfile => 'My profile';

  @override
  String get menuSettings => 'Settings';

  @override
  String get menuPrivacy => 'Privacy';

  @override
  String get menuSecurity => 'Security';

  @override
  String get menuDevices => 'Linked devices';

  @override
  String get menuNotifications => 'Notifications';

  @override
  String get menuStorage => 'Storage';

  @override
  String get menuHelp => 'Help & Support';

  @override
  String get menuReport => 'Report a problem';

  @override
  String get menuAbout => 'About GudVib';

  @override
  String get menuSignOut => 'Sign out';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get tagline => 'Good vibes, good talk.';

  @override
  String get aboutVersion => 'App version';

  @override
  String get aboutServer => 'Server';

  @override
  String get serverChecking => 'Checking…';

  @override
  String get serverOk => 'Connected. You are up to date.';

  @override
  String get serverUpdateAvailable => 'Connected. An update is available.';

  @override
  String get serverUpdateRequired =>
      'Update required: this version is no longer supported.';

  @override
  String get serverNotConfigured => 'No server is configured for this build.';

  @override
  String get serverOffline => 'Server unreachable. Check your connection.';

  @override
  String get serverError => 'The server returned an error.';

  @override
  String get retry => 'Retry';

  @override
  String get licenses => 'Open-source licences';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get backHome => 'Back to home';

  @override
  String get demoBanner => 'Demo mode: fictitious content, nothing is sent';

  @override
  String get myStatus => 'My status';

  @override
  String get searchChats => 'Search a chat…';

  @override
  String get online => 'Online';

  @override
  String get videoCall => 'Video call';

  @override
  String get audioCall => 'Voice call';

  @override
  String get writeMessage => 'Write a message…';

  @override
  String get attach => 'Attach a file';

  @override
  String get send => 'Send';

  @override
  String get createGroup => 'Create a group';

  @override
  String get createGroupHint => 'Bring your people together';

  @override
  String get yourGroups => 'Your groups';

  @override
  String get stayConnected => 'Stay connected';

  @override
  String get stayConnectedBody => 'Call your friends and family';

  @override
  String get newCall => 'New call';

  @override
  String get recentCalls => 'Recent calls';

  @override
  String get followers => 'Followers';

  @override
  String get following => 'Following';

  @override
  String get friends => 'Friends';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get memberSince => 'Member since 12 January 2026';

  @override
  String get account => 'Account';

  @override
  String get appearance => 'Appearance';

  @override
  String get language => 'Language';

  @override
  String get manageProfile => 'Manage your information';

  @override
  String get premium => 'GudVib Premium';

  @override
  String get premiumHint => 'More possibilities';

  @override
  String memberCount(int count) {
    return '$count members';
  }
}
