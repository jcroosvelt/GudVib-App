// Screens of features whose server side does not exist yet. Demo mode only,
// under its "fictitious content" banner; see
// docs/architecture/UPCOMING_FEATURES.md.
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/coming_soon.dart';
import '../../demo/demo_data.dart';

/// Attachment choices of a conversation: a floating panel of round coloured
/// buttons above the composer, as in the messengers people know.
Future<void> showAttachSheet(BuildContext context) async {
  final screen = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      Widget choice(IconData icon, String label, Color color, Object value) =>
          InkWell(
            borderRadius: BorderRadius.circular(Spacing.m),
            onTap: () => Navigator.pop(context, value),
            child: SizedBox(
              width: 88,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    child: Icon(icon, size: 28),
                  ),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 76),
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 18,
                children: [
                  choice(
                    Icons.insert_drive_file,
                    'Document',
                    const Color(0xFF7F66FF),
                    const DocumentPreview(),
                  ),
                  choice(
                    Icons.photo_camera,
                    'Caméra',
                    const Color(0xFFE5386D),
                    false,
                  ),
                  choice(
                    Icons.photo_library,
                    'Galerie',
                    const Color(0xFFB455E0),
                    const GalleryPreview(),
                  ),
                  choice(
                    Icons.headphones,
                    'Audio',
                    const Color(0xFFF96533),
                    false,
                  ),
                  choice(
                    Icons.location_on,
                    'Position',
                    const Color(0xFF1FA855),
                    const LocationPreview(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  if (!context.mounted) return;
  if (screen is Widget) {
    openPreview(context, screen);
  } else if (screen != null) {
    comingSoon(context);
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
          label: const Text('Envoyer (compressé, haute qualité)'),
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
            'Chacun reçoit le message en privé, même sans vous avoir en '
            'contact, sauf s’il a refusé les diffusions.',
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nouveau statut')),
    body: ListView(
      children: [
        for (final (icon, label, hint) in const [
          (Icons.text_fields, 'Texte', ''),
          (Icons.photo_library, 'Photo ou vidéo', 'Vidéo de 5 minutes au plus'),
          (Icons.mic, 'Voix', ''),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            subtitle: hint.isEmpty ? null : Text(hint),
            onTap: () => comingSoon(context),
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
