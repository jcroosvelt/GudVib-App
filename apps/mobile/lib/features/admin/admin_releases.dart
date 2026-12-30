// A new version of the application, in one button: the file is chosen on the
// phone, sent to GitHub in place of the previous one, then the team announces
// it with the button that installs it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_client.dart';
import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';
import 'apk_file.dart';
import 'github_releases.dart';

const _keyName = 'github-releases-key';

/// Where the key is kept, encrypted by the phone.
final releaseKeyProvider = Provider(
  (ref) => (
    read: () => const FlutterSecureStorage().read(key: _keyName),
    write: (String? key) =>
        const FlutterSecureStorage().write(key: _keyName, value: key),
  ),
);

final apkPickerProvider = Provider<Future<ApkFile?> Function()>(
  (ref) => pickApk,
);

class AdminReleasesScreen extends StatelessWidget {
  const AdminReleasesScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Versions de l’application',
    path: 'releases',
    builder: _page,
  );
}

/// Only the version on offer is shown: the previous ones are gone.
List<Widget> _page(BuildContext context, WidgetRef ref, Json data) => [
  const _Publish(),
  for (final release in itemsOf(data))
    if (release['status'] == 'published')
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Panel(
          child: ListTile(
            title: Text('GudVib ${release['version']}'),
            subtitle: Text(
              '${((release['size'] as num? ?? 0) / (1024 * 1024)).ceil()} Mo'
              ' · ${day(context, release['at'])}',
            ),
            trailing: IconButton(
              tooltip: 'Retirer',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _withdraw(context, ref, release),
            ),
          ),
        ),
      ),
];

Future<void> _withdraw(
  BuildContext context,
  WidgetRef ref,
  Json release,
) async {
  final store = ref.read(releaseKeyProvider);
  final client = ref.read(httpClientProvider);
  if (!await confirm(context, 'Retirer cette version ?', 'Retirer') ||
      !context.mounted) {
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  if (!await adminDo(context, ref, 'DELETE', 'releases/${release['id']}')) {
    return;
  }
  // The file goes too, when this phone holds the key.
  final key = await store.read();
  if (key == null) return;
  try {
    await GitHubReleases(
      client,
      key,
    ).remove('v${release['version']}-${release['build']}');
  } on GitHubFailure {
    messenger.showSnackBar(
      const SnackBar(content: Text('Le fichier reste sur GitHub.')),
    );
  }
}

class _Publish extends ConsumerStatefulWidget {
  const _Publish();

  @override
  ConsumerState<_Publish> createState() => _PublishState();
}

class _PublishState extends ConsumerState<_Publish> {
  final _notes = TextEditingController();
  ApkFile? _file;

  /// What is being done, while it lasts.
  String? _doing;
  double? _done;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _now(String? doing, [double? done]) {
    if (mounted) {
      setState(() {
        _doing = doing;
        _done = done;
      });
    }
  }

  void _say(String said) {
    if (said.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
    }
  }

  Future<void> _choose() async {
    try {
      final file = await ref.read(apkPickerProvider)();
      if (file != null && mounted) setState(() => _file = file);
    } on FormatException {
      _say('Ce fichier n’est pas un APK de GudVib.');
    } on Exception {
      _say('Le fichier n’a pas pu être lu.');
    }
  }

  /// The key, asked once and tried at once.
  Future<GitHubReleases?> _github() async {
    final store = ref.read(releaseKeyProvider);
    final client = ref.read(httpClientProvider);
    final kept = await store.read();
    if (kept != null) return GitHubReleases(client, kept);
    if (!mounted) return null;
    final pasted = await showDialog<String>(
      context: context,
      builder: (context) => const _KeyDialog(),
    );
    if (pasted == null) return null;
    final key = githubKey(pasted);
    if (key == null) throw const FormatException('key');
    final github = GitHubReleases(client, key);
    _now('Vérification de la clé…');
    await github.verify();
    await store.write(key);
    return github;
  }

  Future<String> _send(ApkFile file) async {
    final admin = ref.read(adminRepositoryProvider)!;
    _now('Vérification…');
    final announced = itemsOf(await admin.read('releases'));
    if (announced.any((r) => (r['build'] as num? ?? 0) >= file.build)) {
      return 'La version ${file.version} n’est pas plus récente que celle '
          'déjà publiée.';
    }
    final github = await _github();
    if (github == null) return '';
    var shown = -1;
    final tag = await github.upload(
      version: file.version,
      build: file.build,
      bytes: file.open(),
      length: file.length,
      progress: (done) {
        final percent = (done * 100).floor();
        if (percent != shown) {
          shown = percent;
          _now('Téléversement $percent %', done);
        }
      },
    );
    _now('Annonce à tous…');
    try {
      await admin.send('POST', 'releases', {
        'tag': tag,
        'notes': _notes.text.trim(),
      });
    } on AuthFailure {
      await github.remove(tag);
      rethrow;
    }
    // Only the latest stays.
    await github.keepOnly(tag);
    _notes.clear();
    if (mounted) setState(() => _file = null);
    ref.invalidate(adminPageProvider);
    return 'GudVib ${file.version} est publiée.';
  }

  Future<void> _publish(ApkFile file) async {
    final store = ref.read(releaseKeyProvider);
    _now('…');
    String said;
    try {
      said = await _send(file);
    } on FormatException {
      said = 'Ce n’est pas une clé GitHub : elle commence par « github_pat_ ».';
    } on GitHubFailure catch (error) {
      if (error.refused) await store.write(null);
      said = error.refused
          ? 'GitHub refuse la clé (droit « Contents : Read and write » '
                'sur GudVib-App). Publiez à nouveau pour la recoller.'
          : 'GitHub n’a pas répondu. Réessayez.';
    } on AuthFailure {
      said = 'Le serveur n’a pas accepté. Réessayez.';
    } on Exception {
      said = 'L’envoi a échoué. Réessayez.';
    }
    _say(said);
    _now(null);
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );

  @override
  Widget build(BuildContext context) {
    final file = _file;
    final busy = _doing != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Fichier APK signé'),
        Panel(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 10,
            children: [
              OutlinedButton(
                onPressed: busy ? null : _choose,
                child: const Text('Choisir un fichier'),
              ),
              Expanded(
                child: Text(
                  file == null
                      ? 'Aucun fichier choisi'
                      : 'GudVib ${file.version} · '
                            '${(file.length / (1024 * 1024)).ceil()} Mo',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _label('Nouveautés (facultatif)'),
        TextField(
          controller: _notes,
          enabled: !busy,
          maxLength: 500,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 14),
        if (_doing case final doing?) ...[
          LinearProgressIndicator(value: _done),
          const SizedBox(height: 6),
          Text(doing),
        ] else
          FilledButton.icon(
            onPressed: file == null ? null : () => _publish(file),
            icon: const Icon(Icons.upload),
            label: const Text('Publier la version'),
          ),
      ],
    );
  }
}

class _KeyDialog extends StatefulWidget {
  const _KeyDialog();

  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Clé GitHub, une seule fois'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Elle permet à l’App de déposer le fichier. Créez-la pour le seul '
            'dépôt GudVib-App, droit « Contents : Read and write ».',
          ),
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(
                'https://github.com/settings/personal-access-tokens/new',
              ),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('Créer la clé'),
          ),
          TextField(
            controller: _key,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Coller la clé'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _key.text),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}
