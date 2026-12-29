import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'admin_parts.dart';
import 'admin_repository.dart';

/// Every account: found by name, suspended, reactivated or signed out.
class AdminAccounts extends StatefulWidget {
  const AdminAccounts({super.key});

  @override
  State<AdminAccounts> createState() => _AdminAccountsState();
}

class _AdminAccountsState extends State<AdminAccounts> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminAccounts,
      path: 'admin/users?q=${Uri.encodeQueryComponent(_query)}',
      header: Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 0),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: l10n.adminSearch,
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
      ),
      builder: (context, data, act) {
        final users = data.rows('items');
        if (users.isEmpty) return const [AdminEmpty()];
        return [for (final user in users) _tile(context, user, act)];
      },
    );
  }

  Widget _tile(BuildContext context, AdminRow user, AdminAct act) {
    final l10n = AppLocalizations.of(context);
    final suspended = user.text('status') == 'suspended';
    final name = user.text('displayName').isEmpty
        ? l10n.adminNoProfile
        : user.text('displayName');
    final id = user.text('id');
    Future<void> run(String action, String question) async {
      if (await adminConfirm(context, question)) {
        await act((r) => r.post('admin/users/$id/$action'));
      }
    }

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text(name.characters.first.toUpperCase())),
        title: Text(name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              [
                if (user.text('username').isNotEmpty)
                  '@${user.text('username')}',
                l10n.adminSince(user.day('createdAt')),
                l10n.adminDeviceCount(user.number('devices')),
              ].join(' · '),
            ),
            Wrap(
              spacing: 4,
              children: [
                if (user.flag('admin')) const AdminTag('Admin'),
                if (suspended) AdminTag(l10n.adminSuspended, alert: true),
                if (user.number('reports') > 0)
                  AdminTag(
                    l10n.adminReportCount(user.number('reports')),
                    alert: true,
                  ),
              ],
            ),
          ],
        ),
        // Nothing can be done against an administrator.
        trailing: user.flag('admin')
            ? null
            : PopupMenuButton<String>(
                onSelected: (action) => switch (action) {
                  'suspend' => run(action, l10n.adminSuspendAsk(name)),
                  'reactivate' => run(action, l10n.adminReactivateAsk(name)),
                  _ => run(action, l10n.adminSignOutAsk(name)),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: suspended ? 'reactivate' : 'suspend',
                    child: Text(
                      suspended ? l10n.adminReactivate : l10n.adminSuspend,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'sign-out',
                    child: Text(l10n.adminSignOut),
                  ),
                ],
              ),
      ),
    );
  }
}
