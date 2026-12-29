import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../account/failure_message.dart';
import '../account/loaded_body.dart';
import '../auth/data/auth_repository.dart';
import '../settings/presentation/settings_widgets.dart';
import '../../l10n/app_localizations.dart';
import 'admin_repository.dart';
import 'announcement_banner.dart';

/// A list of the server, with actions that reload it.
abstract class _Page extends ConsumerStatefulWidget {
  const _Page({super.key});
}

abstract class _PageState<W extends _Page, T extends Object>
    extends ConsumerState<W> {
  final body = GlobalKey<LoadedBodyState<T>>();

  AdminRepository get admin => ref.read(adminRepositoryProvider)!;

  String get title;
  Future<T> load();
  Widget content(BuildContext context, T data);

  /// Above the list, kept while it reloads.
  List<Widget> header(BuildContext context) => const [];

  /// Runs a change, says why it failed, and shows the new state.
  Future<void> run(Future<void> Function() change, [String? done]) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await change();
      if (done != null) {
        messenger.showSnackBar(SnackBar(content: Text(done)));
      }
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
    if (mounted) await body.currentState?.load();
  }

  Future<bool> confirm(String question, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) => SectionPage(
    title: title,
    children: [
      ...header(context),
      LoadedBody<T>(key: body, load: load, builder: content),
    ],
  );
}

Widget _empty(String text) => Padding(
  padding: const EdgeInsets.all(32),
  child: Text(text, textAlign: TextAlign.center),
);

Widget _card(List<Widget> children) => Card(
  margin: const EdgeInsets.symmetric(horizontal: Spacing.m, vertical: 4),
  child: Padding(
    padding: const EdgeInsets.all(Spacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);

Widget _actions(List<Widget> buttons) => Padding(
  padding: const EdgeInsets.only(top: Spacing.s),
  child: Wrap(spacing: Spacing.s, runSpacing: 4, children: buttons),
);

const _bold = TextStyle(fontWeight: FontWeight.w700);

/// A search box that asks the server once typing pauses.
class _Search extends StatefulWidget {
  const _Search(this.hint, this.onChanged);

  final String hint;
  final void Function(String) onChanged;

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  Timer? _pause;

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
    child: TextField(
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search),
        border: const OutlineInputBorder(),
      ),
      onChanged: (value) {
        _pause?.cancel();
        _pause = Timer(
          const Duration(milliseconds: 350),
          () => widget.onChanged(value),
        );
      },
    ),
  );
}

class AdminUsersPage extends _Page {
  const AdminUsersPage({super.key});

  @override
  ConsumerState<AdminUsersPage> createState() => _UsersState();
}

class _UsersState extends _PageState<AdminUsersPage, List<Json>> {
  var _query = '';
  var _suspendedOnly = false;

  @override
  String get title => 'Comptes';

  @override
  Future<List<Json>> load() => admin.list('admin/users', {
    'q': _query,
    if (_suspendedOnly) 'status': 'suspended',
  });

  @override
  List<Widget> header(BuildContext context) => [
    _Search('Pseudo ou nom', (value) {
      _query = value;
      body.currentState?.load();
    }),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.m, vertical: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilterChip(
          label: const Text('Suspendus seulement'),
          selected: _suspendedOnly,
          onSelected: (value) {
            setState(() => _suspendedOnly = value);
            body.currentState?.load();
          },
        ),
      ),
    ),
  ];

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Aucun compte.')
      : Column(children: [for (final user in data) _user(user)]);

  Widget _user(Json user) {
    final path = 'admin/users/${user['id']}';
    final name = user['displayName'] as String? ?? 'Sans pseudo';
    final suspended = user['status'] == 'suspended';
    final isAdmin = user['admin'] == true;
    final reports = (user['reports'] as num?)?.toInt() ?? 0;
    return _card([
      Text(
        '$name${isAdmin ? '  🛡️' : ''}${suspended ? '  · suspendu' : ''}',
        style: _bold,
      ),
      Text(
        '${user['username'] == null ? '' : '@${user['username']} · '}'
        'inscrit le ${day(user['createdAt'])} · vu le '
        '${day(user['lastActiveOn'])} · ${user['devices']} appareil(s)'
        '${reports > 0 ? ' · $reports signalement(s)' : ''}',
      ),
      _actions([
        if (suspended)
          FilledButton.tonal(
            onPressed: () =>
                run(() => admin.post('$path/reactivate'), 'Compte réactivé'),
            child: const Text('Réactiver'),
          )
        else if (!isAdmin)
          FilledButton.tonal(
            onPressed: () async {
              if (await confirm(
                'Suspendre $name ? Ses appareils seront déconnectés.',
                'Suspendre',
              )) {
                await run(() => admin.post('$path/suspend'), 'Compte suspendu');
              }
            },
            child: const Text('Suspendre'),
          ),
        if (!isAdmin) ...[
          TextButton(
            onPressed: () async {
              if (await confirm(
                'Déconnecter tous les appareils de $name ?',
                'Déconnecter',
              )) {
                await run(
                  () => admin.post('$path/sign-out'),
                  'Appareils déconnectés',
                );
              }
            },
            child: const Text('Déconnecter'),
          ),
          TextButton(
            onPressed: () async {
              if (await confirm('Retirer la photo de $name ?', 'Retirer')) {
                await run(() => admin.delete('$path/photo'), 'Photo retirée');
              }
            },
            child: const Text('Retirer la photo'),
          ),
        ],
      ]),
    ]);
  }
}

const _reasons = {
  'spam': 'Indésirable',
  'harassment': 'Harcèlement',
  'impersonation': 'Usurpation d’identité',
  'illegal_content': 'Contenu illégal',
  'abuse': 'Abus',
  'illegal': 'Contenu illégal',
  'sexual': 'Contenu sexuel',
  'violence': 'Violence',
  'other': 'Autre',
};

class AdminReportsPage extends _Page {
  const AdminReportsPage({super.key});

  @override
  ConsumerState<AdminReportsPage> createState() => _ReportsState();
}

class _ReportsState extends _PageState<AdminReportsPage, List<Json>> {
  @override
  String get title => 'Signalements';

  @override
  Future<List<Json>> load() => admin.list('admin/reports');

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Rien à examiner. Bonnes vibes ✨')
      : Column(children: [for (final report in data) _report(report)]);

  Widget _report(Json report) {
    final channel = report['kind'] == 'channel';
    final target = report['targetName'] as String? ?? 'Compte supprimé';
    final handle = report['target'];
    final path =
        'admin/reports/${channel ? 'channels' : 'users'}/${report['id']}';

    Widget decide(String label, String decision, [String? question]) =>
        (question == null ? TextButton.new : FilledButton.tonal)(
          onPressed: () async {
            if (question != null && !await confirm(question, label)) return;
            await run(
              () => admin.post(path, {'decision': decision}),
              'Signalement traité',
            );
          },
          child: Text(label),
        );

    return _card([
      Text(
        '${channel ? '📣' : '👤'} $target'
        '${handle == null ? '' : ' (@$handle)'}',
        style: _bold,
      ),
      Text(
        '${_reasons[report['reason']] ?? report['reason']} · '
        '${day(report['createdAt'])}',
      ),
      if (report['details'] case final String details) Text('« $details »'),
      if (report['excerpt'] case final String excerpt)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            excerpt,
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        ),
      _actions([
        decide('Classer', 'dismiss'),
        if (channel && report['hasPost'] == true)
          decide(
            'Retirer la publication',
            'remove_post',
            'Supprimer définitivement cette publication ?',
          ),
        if (channel)
          decide(
            'Suspendre le canal',
            'suspend_channel',
            'Suspendre le canal $target ?',
          ),
        if (!channel && handle != null)
          decide('Suspendre le compte', 'suspend', 'Suspendre $target ?'),
      ]),
    ]);
  }
}

const _categories = {
  'help': 'Aide',
  'bug': 'Problème',
  'idea': 'Idée',
  'other': 'Autre',
};

class AdminSupportPage extends _Page {
  const AdminSupportPage({super.key});

  @override
  ConsumerState<AdminSupportPage> createState() => _SupportState();
}

class _SupportState extends _PageState<AdminSupportPage, List<Json>> {
  @override
  String get title => 'Demandes d’aide';

  @override
  Future<List<Json>> load() => admin.list('admin/support');

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Aucune demande.')
      : Column(children: [for (final request in data) _request(request)]);

  Widget _request(Json request) {
    final handled = request['handledAt'] != null;
    final path = 'admin/support/${request['id']}';
    return _card([
      Text(
        '${_categories[request['category']] ?? request['category']} · '
        '${request['displayName'] ?? 'Sans pseudo'} · '
        '${day(request['createdAt'])}',
        style: _bold,
      ),
      Text('${request['details']}'),
      if (request['reply'] case final String reply)
        Padding(
          padding: const EdgeInsets.only(top: Spacing.s),
          child: Text('↪ $reply'),
        ),
      _actions([
        FilledButton.tonal(
          onPressed: () async {
            final reply = await showDialog<String>(
              context: context,
              builder: (_) => const _ReplyDialog(),
            );
            if (reply == null || reply.trim().isEmpty) return;
            await run(
              () => admin.post(path, {'reply': reply}),
              'Réponse envoyée',
            );
          },
          child: const Text('Répondre'),
        ),
        if (!handled)
          TextButton(
            onPressed: () => run(() => admin.post(path, const {})),
            child: const Text('Marquer traitée'),
          ),
      ]),
    ]);
  }
}

class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog();

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Répondre'),
    content: TextField(
      controller: _reply,
      autofocus: true,
      maxLength: 2000,
      minLines: 3,
      maxLines: 8,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _reply.text),
        child: const Text('Envoyer'),
      ),
    ],
  );
}

class AdminChannelsPage extends _Page {
  const AdminChannelsPage({super.key});

  @override
  ConsumerState<AdminChannelsPage> createState() => _ChannelsState();
}

class _ChannelsState extends _PageState<AdminChannelsPage, List<Json>> {
  var _query = '';

  @override
  String get title => 'Canaux et groupes publics';

  @override
  Future<List<Json>> load() => admin.list('admin/channels', {'q': _query});

  @override
  List<Widget> header(BuildContext context) => [
    _Search('Nom ou adresse', (value) {
      _query = value;
      body.currentState?.load();
    }),
  ];

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Aucun résultat.')
      : Column(children: [for (final channel in data) _channel(channel)]);

  Widget _channel(Json channel) {
    final path = 'admin/channels/${channel['id']}';
    final verified = channel['verified'] == true;
    final suspended = channel['suspended'] == true;
    final handle = channel['handle'];
    return _card([
      Text(
        '${channel['kind'] == 'group' ? '👥 ' : '📣 '}'
        '${channel['name']}${verified ? '  ✅' : ''}'
        '${suspended ? '  · suspendu' : ''}',
        style: _bold,
      ),
      Text(
        '${handle == null ? 'Privé' : '@$handle'} · '
        '${channel['subscribers']} '
        '${channel['kind'] == 'group' ? 'membre(s)' : 'abonné(s)'} · '
        '${channel['posts']} publication(s)',
      ),
      _actions([
        FilledButton.tonal(
          onPressed: () =>
              run(() => admin.patch(path, {'verified': !verified})),
          child: Text(verified ? 'Retirer la certification' : 'Certifier'),
        ),
        TextButton(
          onPressed: () async {
            if (!suspended &&
                !await confirm('Suspendre ${channel['name']} ?', 'Suspendre')) {
              return;
            }
            await run(() => admin.patch(path, {'suspended': !suspended}));
          },
          child: Text(suspended ? 'Rétablir' : 'Suspendre'),
        ),
      ]),
    ]);
  }
}

class AdminAnnouncementsPage extends _Page {
  const AdminAnnouncementsPage({super.key});

  @override
  ConsumerState<AdminAnnouncementsPage> createState() => _AnnouncementsState();
}

class _AnnouncementsState
    extends _PageState<AdminAnnouncementsPage, List<Json>> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  var _tone = 'info';
  var _days = 3;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  String get title => 'Annonces';

  @override
  Future<List<Json>> load() => admin.list('admin/announcements');

  Future<void> _publish() async {
    if (_title.text.trim().isEmpty || _text.text.trim().isEmpty) return;
    await run(() async {
      await admin.post('admin/announcements', {
        'title': _title.text,
        'text': _text.text,
        'tone': _tone,
        'days': _days,
      });
      _title.clear();
      _text.clear();
      ref.invalidate(announcementsProvider);
    }, 'Annonce publiée');
  }

  @override
  List<Widget> header(BuildContext context) => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.s,
        children: [
          TextField(
            controller: _title,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Titre'),
          ),
          TextField(
            controller: _text,
            maxLength: 500,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          Wrap(
            spacing: Spacing.s,
            children: [
              for (final entry in announcementTones.entries)
                ChoiceChip(
                  label: Text('${entry.value.emoji} ${entry.value.label}'),
                  selected: _tone == entry.key,
                  onSelected: (_) => setState(() => _tone = entry.key),
                ),
            ],
          ),
          Wrap(
            spacing: Spacing.s,
            children: [
              for (final days in const [1, 3, 7, 30])
                ChoiceChip(
                  label: Text('$days j'),
                  selected: _days == days,
                  onSelected: (_) => setState(() => _days = days),
                ),
            ],
          ),
          FilledButton.icon(
            onPressed: _publish,
            icon: const Icon(Icons.send),
            label: const Text('Publier à tout le monde'),
          ),
        ],
      ),
    ),
    const SectionTitle('En cours'),
  ];

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Aucune annonce en cours.')
      : Column(
          children: [
            for (final news in data)
              _card([
                Text(
                  '${announcementTones[news['tone']]?.emoji ?? ''} '
                  '${news['title']}',
                  style: _bold,
                ),
                Text('${news['text']}'),
                Text('Jusqu’au ${day(news['expiresAt'])}'),
                _actions([
                  TextButton(
                    onPressed: () => run(() async {
                      await admin.delete('admin/announcements/${news['id']}');
                      ref.invalidate(announcementsProvider);
                    }, 'Annonce retirée'),
                    child: const Text('Retirer'),
                  ),
                ]),
              ]),
          ],
        );
}

const _switches = {
  'signups.closed': (
    'Fermer les inscriptions',
    'Les comptes existants se connectent toujours.',
  ),
  'channels.creation_paused': (
    'Suspendre la création de canaux et groupes publics',
    'Ceux qui existent continuent.',
  ),
};

class AdminSettingsPage extends _Page {
  const AdminSettingsPage({super.key});

  @override
  ConsumerState<AdminSettingsPage> createState() => _SettingsState();
}

class _SettingsState extends _PageState<AdminSettingsPage, Json> {
  @override
  String get title => 'Interrupteurs et versions';

  @override
  Future<Json> load() => admin.read('admin/settings');

  @override
  Widget content(BuildContext context, Json data) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in rows(data['switches']))
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(_switches[item['key']]?.$1 ?? '${item['key']}'),
          subtitle: Text(_switches[item['key']]?.$2 ?? ''),
          value: item['enabled'] == true,
          onChanged: (on) async {
            if (on &&
                !await confirm(
                  '${_switches[item['key']]?.$1} ?',
                  'Confirmer',
                )) {
              return;
            }
            await run(
              () => admin.put('admin/settings/switches/${item['key']}', {
                'enabled': on,
              }),
            );
          },
        ),
      const SectionTitle('Versions de l’application'),
      for (final version in rows(data['versions']))
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text('${version['platform']}'),
          subtitle: Text(
            'Minimum ${version['minimum']} · dernière ${version['latest']}',
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () async {
            final chosen = await showDialog<Json>(
              context: context,
              builder: (_) => _VersionsDialog(version),
            );
            if (chosen == null) return;
            await run(
              () => admin.put(
                'admin/settings/versions/${version['platform']}',
                chosen,
              ),
              'Versions enregistrées',
            );
          },
        ),
    ],
  );
}

class _VersionsDialog extends StatefulWidget {
  const _VersionsDialog(this.version);

  final Json version;

  @override
  State<_VersionsDialog> createState() => _VersionsDialogState();
}

class _VersionsDialogState extends State<_VersionsDialog> {
  late final _minimum = TextEditingController(
    text: '${widget.version['minimum']}',
  );
  late final _latest = TextEditingController(
    text: '${widget.version['latest']}',
  );

  @override
  void dispose() {
    _minimum.dispose();
    _latest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.version['platform']}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _minimum,
          decoration: const InputDecoration(
            labelText: 'Version minimale',
            helperText: 'En dessous, l’application n’est plus acceptée.',
            helperMaxLines: 2,
          ),
        ),
        TextField(
          controller: _latest,
          decoration: const InputDecoration(labelText: 'Dernière version'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, <String, Object?>{
          'minimum': _minimum.text.trim(),
          'latest': _latest.text.trim(),
        }),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}

const _actionsDone = {
  'user.suspended': 'Compte suspendu',
  'user.reactivated': 'Compte réactivé',
  'user.signed_out': 'Appareils déconnectés',
  'user.photo_removed': 'Photo retirée',
  'report.user_dismiss': 'Signalement classé',
  'report.user_suspend': 'Signalement : compte suspendu',
  'report.channel_dismiss': 'Signalement classé',
  'report.channel_remove_post': 'Publication retirée',
  'report.channel_suspend_channel': 'Signalement : canal suspendu',
  'channel.verified': 'Canal certifié',
  'channel.unverified': 'Certification retirée',
  'channel.suspended': 'Canal suspendu',
  'channel.restored': 'Canal rétabli',
  'support.handled': 'Demande traitée',
  'announcement.published': 'Annonce publiée',
  'announcement.withdrawn': 'Annonce retirée',
  'switch.on.signups.closed': 'Inscriptions fermées',
  'switch.off.signups.closed': 'Inscriptions ouvertes',
  'switch.on.channels.creation_paused': 'Création de canaux suspendue',
  'switch.off.channels.creation_paused': 'Création de canaux rétablie',
};

class AdminJournalPage extends _Page {
  const AdminJournalPage({super.key});

  @override
  ConsumerState<AdminJournalPage> createState() => _JournalState();
}

class _JournalState extends _PageState<AdminJournalPage, List<Json>> {
  @override
  String get title => 'Journal';

  @override
  Future<List<Json>> load() => admin.list('admin/journal');

  @override
  Widget content(BuildContext context, List<Json> data) => data.isEmpty
      ? _empty('Aucune action pour l’instant.')
      : Column(
          children: [
            for (final line in data)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                title: Text(
                  '${_actionsDone[line['action']] ?? line['action']}'
                  '${line['target'] == null ? '' : ' · @${line['target']}'}',
                ),
                subtitle: Text(
                  '${day(line['createdAt'])} · @${line['admin'] ?? '—'}',
                ),
              ),
          ],
        );
}
