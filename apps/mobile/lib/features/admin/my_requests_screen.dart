import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'admin_moderation.dart';
import 'admin_parts.dart';
import 'admin_repository.dart';

/// One's own messages to the team, and what it answered.
class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.myRequests,
      path: 'me/support',
      builder: (context, data, act) {
        final items = data.rows('items');
        if (items.isEmpty) return const [AdminEmpty()];
        return [
          for (final s in items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Spacing.s,
                  children: [
                    Text(
                      '${supportCategory(l10n, s.text('category'))} · ${s.day('createdAt')}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(s.text('request')),
                    if (s.text('reply').isNotEmpty)
                      Text(
                        '${l10n.teamReply} ${s.text('reply')}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    else
                      Text(
                        s.flag('closed')
                            ? l10n.adminClosed
                            : l10n.awaitingReply,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}
