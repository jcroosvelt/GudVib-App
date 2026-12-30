import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/wallpaper.dart';
import '../demo/demo_data.dart';
import '../demo/demo_mode.dart';
import '../features/chats/presentation/contact_info_screen.dart';
import '../features/presence/presence.dart';
import '../features/account/devices_screen.dart';
import '../features/account/my_data_screen.dart';
import '../features/account/new_device_watch.dart';
import '../features/backup/backup_screen.dart';
import '../features/account/edit_profile_screen.dart';
import '../features/account/people_screen.dart';
import '../features/account/privacy_screen.dart';
import '../features/stories/presentation/status_audience_screen.dart';
import '../features/account/security_screen.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/presentation/pin_screen.dart';
import '../features/auth/presentation/username_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/calls/presentation/calls_screen.dart';
import '../features/contacts/presentation/contacts_screen.dart';
import '../features/contacts/presentation/my_contacts_screen.dart';
import '../features/help/help_screen.dart';
import '../features/premium/subscription_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/presentation/my_profile_screen.dart';
import '../features/chats/presentation/chat_screen.dart';
import '../features/chats/presentation/conversation_screen.dart';
import '../features/chats/presentation/favorites_screen.dart';
import '../features/settings/presentation/data_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/chats/presentation/chats_screen.dart';
import '../features/groups/presentation/group_info_screen.dart';
import '../features/groups/presentation/groups_screen.dart';
import '../features/groups/presentation/new_group_screen.dart';
import '../features/settings/presentation/about_screen.dart';
import '../features/stories/presentation/stories_screen.dart';
import '../l10n/app_localizations.dart';
import 'shell/home_shell.dart';
import '../features/channels/channels_screens.dart';

abstract final class Routes {
  static const chats = '/chats';
  static const groups = '/groups';
  static const stories = '/stories';
  static const calls = '/calls';
  static const about = '/about';
  static const profile = '/profile';
  static const contacts = '/contacts';
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const username = '/username';
  static const pin = '/pin';
  static const editProfile = '/profile/edit';
  static const privacy = '/privacy';
  static const people = '/people';
  static const devices = '/devices';
  static const backup = '/backup';
  static const myData = '/my-data';
  static const security = '/security';
  static const storage = '/storage';
  static const statusAudience = '/status-audience';
  static const favorites = '/favorites';
  static String chat(String id) => '/chat/$id';
  static String groupInfo(String id) => '/chat/$id/info';
  static String contactInfo(String id) => '/chat/$id/contact';
  static const newGroup = '/new-group';
  static const notifications = '/notifications';
  static const help = '/help';
  static const newCall = '/new-call';
  static const subscription = '/subscription';
  static String official(String id) => '/official/$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  final demo = ref.watch(demoModeProvider);
  // Re-runs the redirect below whenever the sign-in state changes.
  final changes = ValueNotifier(0);
  ref.listen(authProvider, (previous, next) {
    // Not for a profile edit: refreshing then would undo the screen's pop.
    if (previous.runtimeType != next.runtimeType) changes.value++;
  });
  ref.onDispose(changes.dispose);
  final router = GoRouter(
    initialLocation: Routes.chats,
    refreshListenable: changes,
    redirect: (context, state) {
      final here = state.matchedLocation;
      if (here == Routes.about) return null;
      final gate = switch (ref.read(authProvider)) {
        AuthLoading() => Routes.splash,
        SignedOut() => Routes.welcome,
        NeedsUsername() => Routes.username,
        NeedsPin() || NeedsNewPin() => Routes.pin,
        SignedIn() => null,
      };
      if (gate == null) {
        const gates = [
          Routes.splash,
          Routes.welcome,
          Routes.username,
          Routes.pin,
        ];
        return gates.contains(here) ? Routes.chats : null;
      }
      // Signing in keeps the screen it started from, with its spinner.
      if (gate == Routes.splash &&
          (here == Routes.welcome || here == Routes.pin)) {
        return null;
      }
      return here == gate ? null : gate;
    },
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(path: '/', redirect: (context, state) => Routes.chats),
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => Scaffold(
          body: Wallpaper(
            child: Center(
              child: Image.asset(
                'assets/brand/mark.png',
                width: 144,
                height: 144,
                semanticLabel: 'GudVib',
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: Routes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: Routes.username,
        builder: (context, state) => const UsernameScreen(),
      ),
      GoRoute(path: Routes.pin, builder: (context, state) => const PinScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => NewDeviceWatch(
          child: PresenceBeat(
            child: HomeShell(navigationShell: navigationShell),
          ),
        ),
        // Order matters: it is the order of the bottom navigation tabs.
        branches: [
          _branch(Routes.chats, const ChatsScreen()),
          _branch(Routes.groups, const GroupsScreen()),
          _branch(Routes.stories, const StoriesScreen()),
          _branch(Routes.calls, const CallsScreen()),
        ],
      ),
      if (!demo) ...[
        GoRoute(
          path: Routes.profile,
          builder: (context, state) => const MyProfileScreen(),
        ),
        GoRoute(
          path: Routes.contacts,
          builder: (context, state) => const MyContactsScreen(),
        ),
        GoRoute(
          path: Routes.newCall,
          builder: (context, state) => const MyContactsScreen(forCall: true),
        ),
      ],
      // What these set stays on the phone: the demo shows the real screens.
      GoRoute(
        path: Routes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: Routes.storage,
        builder: (context, state) => const DataScreen(),
      ),
      GoRoute(
        path: '/official/:id',
        builder: (context, state) => ChannelScreen(state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.subscription,
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: Routes.help,
        builder: (context, state) => const HelpScreen(),
      ),
      // Demo mode only: these screens show fictitious content.
      if (demo) ...[
        GoRoute(
          path: Routes.profile,
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: Routes.contacts,
          builder: (context, state) => const ContactsScreen(),
        ),
        GoRoute(
          path: '/chat/:id',
          builder: (context, state) {
            final id = state.pathParameters['id'];
            final chat = Demo.chats.where((c) => c.id == id).firstOrNull;
            if (chat != null) return ChatScreen(chat: chat);
            final contact = Demo.contacts.where((c) => c.id == id).firstOrNull;
            return contact == null
                ? const _NotFoundScreen()
                : ChatScreen(
                    chat: DemoChat(contact.id, contact.name, '', ''),
                    isNew: true,
                  );
          },
        ),
      ],
      if (!demo) ...[
        GoRoute(
          path: Routes.favorites,
          builder: (context, state) => const FavoritesScreen(),
        ),
      ],
      if (!demo)
        GoRoute(
          path: '/chat/:id',
          builder: (context, state) =>
              ConversationScreen(chatId: state.pathParameters['id']!),
          routes: [
            GoRoute(
              path: 'info',
              builder: (context, state) =>
                  GroupInfoScreen(chatId: state.pathParameters['id']!),
            ),
            GoRoute(
              path: 'contact',
              builder: (context, state) =>
                  ContactInfoScreen(chatId: state.pathParameters['id']!),
            ),
          ],
        ),
      if (!demo)
        GoRoute(
          path: Routes.newGroup,
          builder: (context, state) => const NewGroupScreen(),
        ),
      GoRoute(
        path: Routes.editProfile,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: Routes.statusAudience,
        builder: (context, state) => const StatusAudienceScreen(),
      ),
      GoRoute(
        path: Routes.privacy,
        builder: (context, state) => const PrivacyScreen(),
      ),
      GoRoute(
        path: Routes.people,
        builder: (context, state) => const PeopleScreen(),
      ),
      GoRoute(
        path: Routes.devices,
        builder: (context, state) => const DevicesScreen(),
      ),
      GoRoute(
        path: Routes.myData,
        builder: (context, state) => const MyDataScreen(),
      ),
      GoRoute(
        path: Routes.backup,
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: Routes.security,
        builder: (context, state) => const SecurityScreen(),
      ),
      GoRoute(
        path: Routes.about,
        builder: (context, state) => const AboutScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) {
  return StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (context, state) => screen)],
  );
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notFoundTitle)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              const Icon(Icons.search_off, size: 64),
              Text(
                '404 · ${l10n.notFoundMessage}',
                textAlign: TextAlign.center,
              ),
              FilledButton(
                onPressed: () => context.go(Routes.chats),
                child: Text(l10n.backHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
