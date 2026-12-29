import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../account/loaded_body.dart';
import '../settings/presentation/settings_widgets.dart';
import 'admin_repository.dart';

/// What one asked the team, and what it answered.
class MyRequestsScreen extends ConsumerWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repository = ref.watch(adminRepositoryProvider);
    return SectionPage(
      title: l10n.myRequests,
      children: [
        if (repository != null)
          LoadedBody<List<Json>>(
            load: () => repository.list('me/support'),
            builder: (context, requests) => requests.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(l10n.noRequests, textAlign: TextAlign.center),
                  )
                : Column(
                    children: [
                      for (final request in requests)
                        Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: Spacing.m,
                            vertical: 4,
                          ),
                          child: ListTile(
                            title: Text('${request['details']}'),
                            subtitle: Text(
                              '${day(request['createdAt'])}\n'
                              '${switch (request) {
                                {'reply': final String reply} => '${l10n.teamReply} : $reply',
                                {'handledAt': String _} => l10n.requestHandled,
                                _ => l10n.requestWaiting,
                              }}',
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}
