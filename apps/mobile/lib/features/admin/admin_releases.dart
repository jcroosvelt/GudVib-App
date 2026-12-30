// A new version of the application: its file goes on GitHub, then the team
// announces it here with the button that installs it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminReleasesScreen extends StatelessWidget {
  const AdminReleasesScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Nouvelle version',
    path: 'releases',
    builder: _page,
  );
}

List<Widget> _page(BuildContext context, WidgetRef ref, Json data) => [
  const Heading('1. Déposer le fichier'),
  Panel(
    child: ListTile(
      leading: const Icon(Icons.upload_file_outlined),
      title: const Text('Ouvrir GitHub'),
      subtitle: const Text(
        'Glissez l’APK nommé comme GudVib-1.1.1-5.apk, puis publiez. '
        'L’ancienne version est retirée toute seule.',
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: () => launchUrl(
        Uri.parse('${data['page']}'),
        mode: LaunchMode.externalApplication,
      ),
    ),
  ),
  const Heading('2. Prévenir tout le monde'),
  const _Announce(),
  if (itemsOf(data).isNotEmpty) const Heading('Versions annoncées'),
  for (final release in itemsOf(data))
    Panel(
      child: ListTile(
        title: Text('GudVib ${release['version']}'),
        subtitle: Text(
          '${switch (release['status']) {
            'published' => 'Proposée',
            'withdrawn' => 'Retirée',
            _ => 'Remplacée',
          }} · ${day(context, release['at'])}',
        ),
        trailing: release['status'] != 'published'
            ? null
            : IconButton(
                tooltip: 'Retirer',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(
                        context,
                        'Ne plus proposer cette version ?',
                        'Retirer',
                      ) &&
                      context.mounted) {
                    await adminDo(
                      context,
                      ref,
                      'DELETE',
                      'releases/${release['id']}',
                    );
                  }
                },
              ),
      ),
    ),
];

class _Announce extends ConsumerStatefulWidget {
  const _Announce();

  @override
  ConsumerState<_Announce> createState() => _AnnounceState();
}

class _AnnounceState extends ConsumerState<_Announce> {
  final _notes = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    var said = 'Version annoncée.';
    try {
      await ref.read(adminRepositoryProvider)!.send('POST', 'releases', {
        'notes': _notes.text.trim(),
      });
      _notes.clear();
      ref.invalidate(adminPageProvider);
    } on AuthFailure catch (error) {
      said = switch (error.status) {
        409 =>
          'Rien de nouveau sur GitHub : vérifiez le nom du fichier et que la '
              'version est plus récente.',
        _ => 'GitHub ou le serveur n’a pas répondu. Réessayez.',
      };
    }
    messenger.showSnackBar(SnackBar(content: Text(said)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        TextField(
          controller: _notes,
          maxLength: 500,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'Quoi de neuf'),
        ),
        FilledButton(
          onPressed: _busy ? null : _send,
          child: const Text('Annoncer cette version'),
        ),
      ],
    ),
  );
}
