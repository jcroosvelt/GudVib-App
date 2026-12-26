import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/calls/presentation/calls_screen.dart';
import '../features/chats/presentation/chats_screen.dart';
import '../features/groups/presentation/groups_screen.dart';
import '../features/settings/presentation/about_screen.dart';
import '../features/stories/presentation/stories_screen.dart';
import '../l10n/app_localizations.dart';
import 'shell/home_shell.dart';

abstract final class Routes {
  static const chats = '/chats';
  static const groups = '/groups';
  static const stories = '/stories';
  static const calls = '/calls';
  static const about = '/about';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.chats,
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(path: '/', redirect: (context, state) => Routes.chats),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        // Order matters: it is the order of the bottom navigation tabs.
        branches: [
          _branch(Routes.chats, const ChatsScreen()),
          _branch(Routes.groups, const GroupsScreen()),
          _branch(Routes.stories, const StoriesScreen()),
          _branch(Routes.calls, const CallsScreen()),
        ],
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
        child: FilledButton(
          onPressed: () => context.go(Routes.chats),
          child: Text(l10n.backHome),
        ),
      ),
    );
  }
}
