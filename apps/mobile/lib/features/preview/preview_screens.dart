// Screens of features whose server side does not exist yet. Demo mode only,
// under its "fictitious content" banner; see
// docs/architecture/UPCOMING_FEATURES.md.
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/coming_soon.dart';
import '../../demo/demo_data.dart';
import '../stories/presentation/text_status_editor.dart';

/// Attachment tray of a conversation: the recent photos first, then the other
/// kinds of content, in GudVib's colours.
Future<void> showAttachSheet(BuildContext context) async {
  final choice = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => const _AttachTray(),
  );
  if (!context.mounted) return;
  if (choice is Widget) {
    openPreview(context, choice);
  } else if (choice != null) {
    comingSoon(context);
  }
}

class _AttachTray extends StatelessWidget {
  const _AttachTray();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    void pick(Object value) => Navigator.pop(context, value);
    Widget tile(
      IconData icon,
      String label,
      List<Color> colors,
      Object value,
    ) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
            ),
            child: InkWell(
              onTap: () => pick(value),
              child: SizedBox(
                height: 84,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: 28),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Material(
      color: scheme.surfaceContainerLowest,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 16, 11, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Partager',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => pick(const GalleryPreview()),
                      child: const Text('Toute la galerie'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  itemCount: 6,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => pick(false),
                      child: Image.asset(
                        i.isEven
                            ? 'assets/demo/beach.jpg'
                            : 'assets/demo/sunset.jpg',
                        width: 92,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  tile(Icons.photo_camera, 'Caméra', const [
                    Color(0xFF0B3FE0),
                    Color(0xFF2F6BFF),
                  ], false),
                  tile(Icons.description, 'Document', const [
                    Color(0xFF5B2FD6),
                    Color(0xFF8B5CF6),
                  ], const DocumentPreview()),
                  tile(Icons.graphic_eq, 'Audio', const [
                    Color(0xFFE8740C),
                    Color(0xFFFFA62B),
                  ], false),
                  tile(Icons.near_me, 'Position', const [
                    Color(0xFF0593A8),
                    Color(0xFF12C2D6),
                  ], const LocationPreview()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void openPreview(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

Widget _tile(BuildContext context, int i, {bool video = false}) => InkWell(
  onTap: () => comingSoon(context),
  child: Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        i.isEven ? 'assets/demo/beach.jpg' : 'assets/demo/sunset.jpg',
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
      if (video)
        const Center(
          child: Icon(Icons.play_circle, color: Colors.white, size: 40),
        ),
    ],
  ),
);

Widget _grid(int count) => GridView.count(
  crossAxisCount: 3,
  mainAxisSpacing: 2,
  crossAxisSpacing: 2,
  children: [
    for (var i = 0; i < count; i++)
      Builder(builder: (context) => _tile(context, i, video: i % 4 == 3)),
  ],
);

class GalleryPreview extends StatelessWidget {
  const GalleryPreview({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Galerie')),
    body: _grid(18),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: FilledButton.icon(
          onPressed: () => comingSoon(context),
          icon: const Icon(Icons.send),
          label: const Text('Envoyer (100 Mo au plus, 250 Mo en Premium)'),
        ),
      ),
    ),
  );
}

class DocumentPreview extends StatelessWidget {
  const DocumentPreview({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Document ou fichier')),
    body: ListView(
      children: [
        const ListTile(
          subtitle: Text(
            'Tout type de fichier. Une photo ou une vidéo envoyée ici garde sa '
            'qualité d’origine.',
          ),
        ),
        for (final (name, size) in const [
          ('Programme.pdf', '1,2 Mo'),
          ('Budget.xlsx', '84 Ko'),
          ('Vacances.mp4 (original)', '212 Mo'),
        ])
          ListTile(
            leading: const Icon(Icons.description),
            title: Text(name),
            subtitle: Text(size),
            onTap: () => comingSoon(context),
          ),
      ],
    ),
  );
}

class LocationPreview extends StatelessWidget {
  const LocationPreview({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Position')),
    body: ListView(
      padding: const EdgeInsets.all(Spacing.m),
      children: [
        Container(
          height: 280,
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: const Center(child: Icon(Icons.location_on, size: 64)),
        ),
        for (final (icon, label) in const [
          (Icons.my_location, 'Envoyer ma position actuelle'),
          (Icons.share_location, 'Partager en direct pendant 1 heure'),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () => comingSoon(context),
          ),
      ],
    ),
  );
}

class SharedMediaPreview extends StatelessWidget {
  const SharedMediaPreview({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Médias partagés'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Médias'),
            Tab(text: 'Documents'),
            Tab(text: 'Liens'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _grid(9),
          ListView(
            children: const [
              ListTile(
                leading: Icon(Icons.description),
                title: Text('Programme.pdf'),
                trailing: Icon(Icons.star_outline),
              ),
            ],
          ),
          ListView(
            children: const [
              ListTile(
                leading: Icon(Icons.link),
                title: Text('https://exemple.org/plage'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class BroadcastPreview extends StatefulWidget {
  const BroadcastPreview({super.key});

  @override
  State<BroadcastPreview> createState() => _BroadcastPreviewState();
}

class _BroadcastPreviewState extends State<BroadcastPreview> {
  final _chosen = <String>{};

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nouvelle diffusion')),
    body: ListView(
      children: [
        const ListTile(
          subtitle: Text(
            'Chacun reçoit le message en privé. Jusqu’à 200 contacts qui vous '
            'ont aussi dans les leurs. Avec GudVib Premium : sans limite, '
            'même les personnes qui ne vous ont pas en contact (sauf si elles '
            'refusent les diffusions).',
          ),
        ),
        for (final contact in Demo.contacts)
          CheckboxListTile(
            value: _chosen.contains(contact.id),
            onChanged: (on) => setState(
              () => on! ? _chosen.add(contact.id) : _chosen.remove(contact.id),
            ),
            secondary: Avatar(contact.name),
            title: Text(contact.name),
          ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: FilledButton(
          onPressed: _chosen.isEmpty ? null : () => comingSoon(context),
          child: Text('Écrire à ${_chosen.length} personne(s)'),
        ),
      ),
    ),
  );
}

class StoryComposerPreview extends StatefulWidget {
  const StoryComposerPreview({super.key});

  @override
  State<StoryComposerPreview> createState() => _StoryComposerPreviewState();
}

class _StoryComposerPreviewState extends State<StoryComposerPreview> {
  var _audience = 0;
  var _download = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nouveau statut')),
    body: ListView(
      children: [
        for (final (icon, label, hint) in const [
          (Icons.text_fields, 'Texte', ''),
          (
            Icons.photo_library,
            'Photo ou vidéo',
            '5 minutes au plus ; 100 Mo (250 Mo en Premium)',
          ),
          (Icons.mic, 'Voix', ''),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            subtitle: hint.isEmpty ? null : Text(hint),
            onTap: () => label == 'Texte'
                ? openPreview(context, const TextStatusEditor())
                : comingSoon(context),
          ),
        const Divider(),
        const ListTile(title: Text('Qui peut voir ce statut')),
        RadioGroup<int>(
          groupValue: _audience,
          onChanged: (value) => setState(() => _audience = value!),
          child: const Column(
            children: [
              RadioListTile(value: 0, title: Text('Mes contacts')),
              RadioListTile(value: 1, title: Text('Mes contacts sauf…')),
              RadioListTile(value: 2, title: Text('Seulement avec…')),
            ],
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.download),
          title: const Text('Autoriser le téléchargement'),
          subtitle: const Text(
            'Désactivé, l’application ne propose pas de l’enregistrer. Une '
            'capture d’écran reste possible.',
          ),
          value: _download,
          onChanged: (on) => setState(() => _download = on),
        ),
        const ListTile(
          leading: Icon(Icons.schedule),
          title: Text('Disparaît après 24 heures'),
          subtitle: Text('Jusqu’à 7 jours avec GudVib Premium'),
        ),
      ],
    ),
  );
}

class LivePreview extends StatefulWidget {
  const LivePreview({super.key});

  @override
  State<LivePreview> createState() => _LivePreviewState();
}

class _LivePreviewState extends State<LivePreview> {
  var _video = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Direct')),
    body: Padding(
      padding: const EdgeInsets.all(Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              color: Colors.black87,
              child: Icon(
                _video ? Icons.videocam : Icons.mic,
                color: Colors.white,
                size: 72,
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Avec la vidéo'),
            value: _video,
            onChanged: (value) => setState(() => _video = value),
          ),
          const Text(
            'Toutes les personnes qui vous ont en contact seront prévenues. '
            'Un direct n’est pas chiffré de bout en bout.',
          ),
          const SizedBox(height: Spacing.m),
          FilledButton(
            onPressed: () => comingSoon(context),
            child: const Text('Lancer le direct'),
          ),
        ],
      ),
    ),
  );
}

class AccountSwitcherPreview extends StatelessWidget {
  const AccountSwitcherPreview({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mes comptes')),
    body: ListView(
      children: [
        for (final (name, username, active) in const [
          ('Alex Démo', '@alexdemo', true),
          ('Alex Travail', '@alex.pro', false),
        ])
          ListTile(
            leading: Avatar(name, photo: false),
            title: Text(name),
            subtitle: Text(username),
            trailing: active ? const Icon(Icons.check_circle) : null,
            onTap: () => comingSoon(context),
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Ajouter un compte'),
          onTap: () => comingSoon(context),
        ),
      ],
    ),
  );
}
