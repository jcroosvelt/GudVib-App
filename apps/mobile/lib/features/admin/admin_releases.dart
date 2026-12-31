// A new version of the application, in one button: the file is chosen on the
// phone and sent; the repository's robot publishes it on GitHub, then the team
// announces it with the button that installs it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';
import 'apk_file.dart';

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

/// Only what is on offer, or about to be: the previous ones are gone.
List<Widget> _page(BuildContext context, WidgetRef ref, Json data) => [
  const _Publish(),
  for (final release in itemsOf(data))
    if (release['status'] == 'published' || release['status'] == 'waiting')
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Panel(
          child: ListTile(
            title: Text('GudVib ${release['version']}'),
            subtitle: Text(
              '${((release['size'] as num? ?? 0) / (1024 * 1024)).ceil()} Mo'
              ' · ${release['status'] == 'waiting' ? 'en attente du robot GitHub' : day(context, release['at'])}',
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
  if (await confirm(context, 'Retirer cette version ?', 'Retirer') &&
      context.mounted) {
    await adminDo(context, ref, 'DELETE', 'releases/${release['id']}');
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

  Future<String> _send(ApkFile file) async {
    final admin = ref.read(adminRepositoryProvider)!;
    final api = ref.read(apiClientProvider)!;
    _now('Vérification…');
    final hash = Sha256().toSync().newHashSink();
    await file.open().forEach(hash.add);
    hash.close();
    final sha256 = [
      for (final b in hash.hashSync().bytes)
        b.toRadixString(16).padLeft(2, '0'),
    ].join();
    final upload = await admin.send('POST', 'releases', {
      'version': file.version,
      'build': file.build,
      'size': file.length,
      'sha256': sha256,
      'notes': _notes.text.trim(),
    });
    var shown = -1;
    await api.putStream('${upload['uploadUrl']}', file.open(), file.length, (
      done,
    ) {
      final percent = (done * 100).floor();
      if (percent != shown) {
        shown = percent;
        _now('Téléversement $percent %', done);
      }
    });
    await admin.send('POST', 'releases/${upload['id']}/submit');
    _notes.clear();
    if (mounted) setState(() => _file = null);
    ref.invalidate(adminPageProvider);
    return 'Fichier reçu. Le robot GitHub le publie, puis tout le monde sera '
        'prévenu.';
  }

  Future<void> _publish(ApkFile file) async {
    _now('…');
    String said;
    try {
      said = await _send(file);
    } on AuthFailure catch (error) {
      said = error.status == 409
          ? 'Cette version n’est pas plus récente que celle déjà publiée.'
          : 'Le serveur n’a pas accepté. Réessayez.';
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
          textCapitalization: TextCapitalization.sentences,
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
