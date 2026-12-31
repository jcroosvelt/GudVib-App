// Announcements, what is open or closed, the services and the journal.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/menu_font.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminAnnouncementsScreen extends ConsumerWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => BrandScaffold(
    leading: const BackButton(),
    title: const Text('Bandeau d’information'),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _publish(context, ref),
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Écrire'),
    ),
    body: MenuFont(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 96),
        children: const [_Announcements()],
      ),
    ),
  );
}

/// Read from where everyone reads them.
class _Announcements extends ConsumerWidget {
  const _Announcements();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcements = ref.watch(announcementsProvider).value ?? const [];
    if (announcements.isEmpty) {
      return const Nothing('Aucune annonce affichée en ce moment.');
    }
    return Column(
      children: [
        for (final announcement in announcements)
          Panel(
            child: ListTile(
              title: Text(announcement.title),
              subtitle: Text(announcement.body),
              trailing: IconButton(
                tooltip: 'Retirer',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(
                        context,
                        'Retirer cette annonce ?',
                        'Retirer',
                      ) &&
                      context.mounted &&
                      await adminDo(
                        context,
                        ref,
                        'DELETE',
                        'announcements/${announcement.id}',
                      )) {
                    ref.invalidate(announcementsProvider);
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> _publish(BuildContext context, WidgetRef ref) async {
  final title = TextEditingController();
  final body = TextEditingController();
  var days = 3;
  final send = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Annonce à tous'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              textCapitalization: TextCapitalization.sentences,
              controller: title,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Titre'),
            ),
            TextField(
              textCapitalization: TextCapitalization.sentences,
              controller: body,
              maxLength: 500,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
            StatefulBuilder(
              builder: (context, update) => SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('1 jour')),
                  ButtonSegment(value: 3, label: Text('3 jours')),
                  ButtonSegment(value: 7, label: Text('7 jours')),
                ],
                selected: {days},
                onSelectionChanged: (chosen) =>
                    update(() => days = chosen.first),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Publier'),
        ),
      ],
    ),
  );
  if (send != true || !context.mounted) return;
  if (title.text.trim().isEmpty || body.text.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Il faut un titre et un message.')),
    );
    return;
  }
  if (await adminDo(context, ref, 'POST', 'announcements', {
    'title': title.text.trim(),
    'body': body.text.trim(),
    'days': days,
  }, 'Annonce publiée.')) {
    ref.invalidate(announcementsProvider);
  }
}

class AdminSettingsScreen extends StatelessWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Réglages et services',
    path: 'settings',
    builder: _settings,
  );
}

const _switches = [
  ('registrationsOpen', 'Inscriptions ouvertes', 'Créer un nouveau compte'),
  ('livesEnabled', 'Directs', 'Lancer un direct audio ou vidéo'),
  ('meetingsEnabled', 'Réunions', 'Créer une réunion'),
  ('paymentsOpen', 'Paiements', 'Acheter Premium'),
];

List<Widget> _settings(BuildContext context, WidgetRef ref, Json data) => [
  const Heading('Ouvert aux utilisateurs'),
  Panel(
    child: Column(
      children: [
        for (final (key, title, detail) in _switches)
          SwitchListTile(
            title: Text(title),
            subtitle: Text(detail),
            value: data[key] == true,
            onChanged: (value) async {
              if (!value &&
                  !await confirm(context, 'Fermer « $title » ?', 'Fermer')) {
                return;
              }
              if (!context.mounted) return;
              await adminDo(context, ref, 'PUT', 'settings', {
                for (final (other, _, _) in _switches)
                  other: data[other] == true,
                key: value,
              });
            },
          ),
      ],
    ),
  ),
  const Heading('Services'),
  const _Services(),
];

class _Services extends ConsumerWidget {
  const _Services();

  static const _names = [
    ('database', 'Base de données'),
    ('files', 'Stockage des fichiers'),
    ('calls', 'Appels et directs'),
    ('notifications', 'Notifications'),
    ('payments', 'Paiement'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminPageProvider(('services', ''))).value;
    return Panel(
      child: Column(
        children: [
          for (final (key, name) in _names)
            ListTile(
              dense: true,
              leading: Icon(
                Icons.circle,
                size: 12,
                color: switch (state?[key]) {
                  null => Colors.grey,
                  'ok' => Colors.green,
                  'off' => Colors.grey,
                  _ => Colors.red,
                },
              ),
              title: Text(name),
              trailing: Text(switch (state?[key]) {
                null => '…',
                'ok' => 'En marche',
                'off' => 'Non réglé',
                final problem => '$problem',
              }),
            ),
        ],
      ),
    );
  }
}

class AdminJournalScreen extends StatelessWidget {
  const AdminJournalScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const AdminPage(title: 'Journal', path: 'journal', builder: _journal);
}

const _actions = {
  'user.suspend': 'Compte suspendu',
  'user.restore': 'Compte rétabli',
  'user.sign_out': 'Appareils déconnectés',
  'user.grant_premium': 'Premium offert',
  'user.remove_premium': 'Premium retiré',
  'user.message': 'Message privé envoyé',
  'report.dismiss': 'Signalement ignoré',
  'report.act': 'Signalement suivi d’une suspension',
  'report.delete_post': 'Message public supprimé',
  'channel.verify': 'Canal vérifié',
  'channel.unverify': 'Vérification retirée',
  'channel.suspend': 'Canal suspendu',
  'channel.restore': 'Canal rétabli',
  'premium.plan': 'Prix modifié',
  'gift.create': 'Code cadeau créé',
  'gift.close': 'Code cadeau fermé',
  'announcement.publish': 'Annonce publiée',
  'release.publish': 'Nouvelle version annoncée',
  'release.withdraw': 'Version retirée',
  'announcement.withdraw': 'Annonce retirée',
  'settings.change': 'Réglages modifiés',
  'official.publish': 'Publication officielle',
  'official.delete': 'Publication officielle supprimée',
};

List<Widget> _journal(BuildContext context, WidgetRef ref, Json data) {
  final entries = itemsOf(data);
  if (entries.isEmpty) return const [Nothing('Rien pour le moment.')];
  return [
    Panel(
      child: Column(
        children: [
          for (final entry in entries)
            ListTile(
              dense: true,
              title: Text(_actions[entry['action']] ?? '${entry['action']}'),
              subtitle: Text(
                [
                  if ('${entry['target']}'.isNotEmpty) '${entry['target']}',
                  'par ${entry['admin']}',
                ].join(' · '),
              ),
              trailing: Text(day(context, entry['at'])),
            ),
        ],
      ),
    ),
  ];
}
