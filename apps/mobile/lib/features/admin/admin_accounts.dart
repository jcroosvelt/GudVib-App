// Accounts, what is reported, and public channels.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/avatar.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

const _premiumColor = Color(0xFF1D9BF0);

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Comptes',
    path: 'users',
    search: 'Nom ou pseudo',
    builder: _users,
  );
}

List<Widget> _users(BuildContext context, WidgetRef ref, Json data) {
  final accounts = itemsOf(data);
  if (accounts.isEmpty) return const [Nothing('Aucun compte trouvé.')];
  final danger = Theme.of(context).colorScheme.error;
  return [
    for (final user in accounts)
      Panel(
        child: ListTile(
          leading: Avatar('${user['displayName']}', photo: false),
          title: Text(
            '${user['displayName']}'.isEmpty
                ? 'Sans pseudo'
                : '${user['displayName']}',
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '@${user['username']} · depuis le '
                '${day(context, user['createdAt'])}',
              ),
              Wrap(
                children: [
                  if (user['admin'] == true) const Mark('Admin', Colors.teal),
                  if (user['premiumUntil'] != null)
                    const Mark('Premium', _premiumColor),
                  if (user['suspended'] == true) Mark('Suspendu', danger),
                  if ((user['reports'] as num? ?? 0) > 0)
                    Mark('${user['reports']} signalement(s)', Colors.orange),
                ],
              ),
            ],
          ),
          trailing: const Icon(Icons.more_vert),
          onTap: () => _actions(context, ref, user),
        ),
      ),
  ];
}

Future<void> _actions(BuildContext context, WidgetRef ref, Json user) async {
  final suspended = user['suspended'] == true;
  final until = user['premiumUntil'];
  final choice = await showModalBottomSheet<(String, int)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      Widget line(
        IconData icon,
        String label,
        String action, [
        int months = 0,
      ]) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () => Navigator.pop(context, (action, months)),
      );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                '${user['displayName']}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '@${user['username']} · ${user['devices']} appareil(s)'
                '${until == null ? '' : ' · Premium jusqu’au ${day(context, until)}'}',
              ),
            ),
            line(Icons.mail_outline, 'Écrire en privé (@admin)', 'message'),
            line(
              Icons.card_giftcard,
              'Offrir 1 mois Premium',
              'grant_premium',
              1,
            ),
            line(
              Icons.card_giftcard,
              'Offrir 1 an Premium',
              'grant_premium',
              12,
            ),
            if (until != null)
              line(
                Icons.remove_circle_outline,
                'Retirer Premium',
                'remove_premium',
              ),
            if (user['admin'] != true) ...[
              line(Icons.logout, 'Déconnecter ses appareils', 'sign_out'),
              suspended
                  ? line(Icons.lock_open, 'Rétablir le compte', 'restore')
                  : line(Icons.block, 'Suspendre le compte', 'suspend'),
            ],
          ],
        ),
      );
    },
  );
  if (choice == null || !context.mounted) return;
  final (action, months) = choice;
  final question = switch (action) {
    'suspend' =>
      'Suspendre @${user['username']} ? Le compte ne pourra plus rien envoyer.',
    'sign_out' => 'Déconnecter tous les appareils de @${user['username']} ?',
    'remove_premium' => 'Retirer Premium à @${user['username']} ?',
    _ => null,
  };
  if (question != null && !await confirm(context, question, 'Confirmer')) {
    return;
  }
  if (!context.mounted) return;
  String? text;
  if (action == 'message') {
    text = await _write(context, '${user['username']}');
    if (text == null || !context.mounted) return;
  }
  await adminDo(context, ref, 'POST', 'users/${user['id']}/action', {
    'action': action,
    if (months > 0) 'months': months,
    'text': ?text,
  });
}

/// What "@admin" says to one person. Null when nothing is to be sent.
Future<String?> _write(BuildContext context, String username) async {
  final field = TextEditingController(text: 'Salut @$username, ');
  final text = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Écrire à @$username'),
      content: TextField(
        controller: field,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
        maxLength: 2000,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, field.text.trim()),
          child: const Text('Envoyer'),
        ),
      ],
    ),
  );
  return text == null || text.isEmpty ? null : text;
}

class AdminReportsScreen extends StatelessWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Signalements',
    path: 'reports',
    builder: _reports,
  );
}

const _reasons = {
  'spam': 'Indésirable',
  'abuse': 'Abus',
  'harassment': 'Harcèlement',
  'impersonation': 'Usurpation d’identité',
  'illegal': 'Contenu illégal',
  'illegal_content': 'Contenu illégal',
  'sexual': 'Contenu sexuel',
  'violence': 'Violence',
  'other': 'Autre',
};

List<Widget> _reports(BuildContext context, WidgetRef ref, Json data) {
  final reports = itemsOf(data);
  if (reports.isEmpty) return const [Nothing('Aucun signalement à traiter.')];
  return [
    for (final report in reports)
      Panel(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${report['target']}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Mark(
                  _reasons[report['reason']] ?? '${report['reason']}',
                  Colors.orange,
                ),
              ],
            ),
            Text(
              '${report['kind'] == 'channel' ? 'Canal ou groupe' : 'Compte'}, '
              'signalé par ${report['reporter']} le '
              '${day(context, report['at'])}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if ('${report['details']}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('« ${report['details']} »'),
              ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => _decide(context, ref, report, 'dismiss'),
                  child: const Text('Ignorer'),
                ),
                if (report['kind'] == 'channel' &&
                    '${report['details']}'.isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        _decide(context, ref, report, 'delete_post'),
                    child: const Text('Retirer'),
                  ),
                TextButton(
                  onPressed: () => _decide(context, ref, report, 'act'),
                  child: Text(
                    'Suspendre',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
  ];
}

Future<void> _decide(
  BuildContext context,
  WidgetRef ref,
  Json report,
  String decision,
) async {
  if (decision != 'dismiss' &&
      !await confirm(
        context,
        decision == 'act'
            ? 'Suspendre ${report['target']} ?'
            : 'Supprimer définitivement ce message public ?',
        'Confirmer',
      )) {
    return;
  }
  if (!context.mounted) return;
  await adminDo(
    context,
    ref,
    'POST',
    'reports/${report['kind']}/${report['id']}',
    {'decision': decision},
  );
}

class AdminChannelsScreen extends StatelessWidget {
  const AdminChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Canaux et groupes',
    path: 'channels',
    search: 'Nom ou adresse',
    builder: _channels,
  );
}

List<Widget> _channels(BuildContext context, WidgetRef ref, Json data) {
  final channels = itemsOf(data);
  if (channels.isEmpty) return const [Nothing('Aucun canal trouvé.')];
  return [
    for (final channel in channels)
      Panel(
        child: ListTile(
          leading: Icon(
            channel['kind'] == 'group'
                ? Icons.group_outlined
                : Icons.campaign_outlined,
          ),
          title: Text('${channel['name']}'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${number(channel['members'] as num? ?? 0)} membre(s)'),
              Wrap(
                children: [
                  if (channel['verified'] == true)
                    const Mark('Vérifié', _premiumColor),
                  if (channel['suspended'] == true)
                    Mark('Suspendu', Theme.of(context).colorScheme.error),
                ],
              ),
            ],
          ),
          trailing: PopupMenuButton<Json>(
            onSelected: (body) => adminDo(
              context,
              ref,
              'POST',
              'channels/${channel['id']}',
              body,
            ),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: {'verified': channel['verified'] != true},
                child: Text(
                  channel['verified'] == true
                      ? 'Retirer la vérification'
                      : 'Marquer comme vérifié',
                ),
              ),
              PopupMenuItem(
                value: {'suspended': channel['suspended'] != true},
                child: Text(
                  channel['suspended'] == true ? 'Rétablir' : 'Suspendre',
                ),
              ),
            ],
          ),
        ),
      ),
  ];
}
