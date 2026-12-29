import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../account/loaded_body.dart';
import '../settings/presentation/settings_widgets.dart';
import 'admin_entry.dart';
import 'admin_pages.dart';
import 'admin_repository.dart';

/// The cockpit: the state of the service, then every tool.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _body = GlobalKey<LoadedBodyState<Json>>();

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    // The counts may have moved.
    await _body.currentState?.load();
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(adminRepositoryProvider);
    return SectionPage(
      title: 'Administration',
      children: [
        if (repository != null)
          LoadedBody<Json>(
            key: _body,
            load: () => repository.read('admin/overview'),
            builder: (context, data) => _content(context, data),
          ),
      ],
    );
  }

  Widget _content(BuildContext context, Json data) {
    int n(String key) => (data[key] as num?)?.toInt() ?? 0;
    Widget entry(
      IconData icon,
      String label,
      String hint,
      Widget page, [
      int badge = 0,
    ]) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 26),
      leading: Badge(
        isLabelVisible: badge > 0,
        label: Text('$badge'),
        child: Icon(icon),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(hint),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(page),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Weather(
          reports: n('openReports'),
          requests: n('openSupport'),
          latencyMs: n('latencyMs'),
          onRefresh: () => _body.currentState?.load(),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: Spacing.s,
            runSpacing: Spacing.s,
            children: [
              _Stat('Comptes', '${n('accounts')}', Icons.people),
              _Stat(
                'Nouveaux (24\u00a0h)',
                '${n('newToday')}',
                Icons.fiber_new,
              ),
              _Stat(
                'Nouveaux (7\u00a0j)',
                '${n('newWeek')}',
                Icons.trending_up,
              ),
              _Stat('Actifs (7\u00a0j)', '${n('activeWeek')}', Icons.bolt),
              _Stat('Suspendus', '${n('suspended')}', Icons.block),
              _Stat('Discussions', '${n('chats')}', Icons.chat_bubble_outline),
              _Stat('Groupes', '${n('groups')}', Icons.groups),
              _Stat('Canaux', '${n('channels')}', Icons.campaign),
              _Stat('Groupes publics', '${n('publicGroups')}', Icons.public),
              _Stat('Publications', '${n('posts')}', Icons.article_outlined),
              _Stat('En attente d’envoi', '${n('waiting')}', Icons.schedule),
              _Stat('Fichiers', _size(data['fileBytes']), Icons.attach_file),
              _Stat('Base', _size(data['databaseBytes']), Icons.storage),
            ],
          ),
        ),
        const SectionTitle('Inscriptions des 14 derniers jours'),
        _Signups(rows(data['signups'])),
        if (rows(data['platforms']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Wrap(
              spacing: Spacing.s,
              children: [
                for (final row in rows(data['platforms']))
                  Chip(label: Text('${row['platform']} · ${row['n']}')),
              ],
            ),
          ),
        const SectionTitle('Outils'),
        entry(
          Icons.manage_accounts,
          'Comptes',
          'Chercher, suspendre, déconnecter',
          const AdminUsersPage(),
        ),
        entry(
          Icons.flag_outlined,
          'Signalements',
          'Personnes et canaux à examiner',
          const AdminReportsPage(),
          n('openReports'),
        ),
        entry(
          Icons.support_agent,
          'Demandes d’aide',
          'Répondre aux utilisateurs',
          const AdminSupportPage(),
          n('openSupport'),
        ),
        entry(
          Icons.campaign_outlined,
          'Canaux et groupes publics',
          'Certifier ou suspendre',
          const AdminChannelsPage(),
        ),
        entry(
          Icons.record_voice_over_outlined,
          'Annonces',
          'Un mot à tout le monde',
          const AdminAnnouncementsPage(),
        ),
        entry(
          Icons.tune,
          'Interrupteurs et versions',
          'Inscriptions, canaux, mises à jour',
          const AdminSettingsPage(),
        ),
        entry(
          Icons.history,
          'Journal',
          'Qui a fait quoi, et quand',
          const AdminJournalPage(),
        ),
        const Padding(
          padding: EdgeInsets.all(26),
          child: Text(
            'Les discussions, groupes privés, fichiers et statuts sont chiffrés '
            'sur les appareils : personne ne peut les lire ici, pas même '
            'l’administration.',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

String _size(Object? bytes) {
  var value = (bytes as num?)?.toDouble() ?? 0;
  const units = ['o', 'Ko', 'Mo', 'Go', 'To'];
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}

/// What needs attention, told as a weather report.
class _Weather extends StatelessWidget {
  const _Weather({
    required this.reports,
    required this.requests,
    required this.latencyMs,
    required this.onRefresh,
  });

  final int reports;
  final int requests;
  final int latencyMs;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final waiting = reports + requests;
    final (sky, title) = waiting == 0 && latencyMs < 500
        ? ('☀️', 'Grand beau sur GudVib')
        : reports < 5 && latencyMs < 1500
        ? ('⛅', 'Quelques nuages')
        : ('⛈️', 'Avis de tempête');
    return Container(
      margin: const EdgeInsets.all(Spacing.m),
      padding: const EdgeInsets.all(Spacing.m),
      decoration: BoxDecoration(
        gradient: adminGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Text(sky, style: const TextStyle(fontSize: 44)),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                Text(
                  '$reports signalement(s) · $requests demande(s) · '
                  'base en $latencyMs ms',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualiser',
            color: Colors.white,
            icon: const Icon(Icons.refresh),
            onPressed: onRefresh,
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 108,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.s),
          child: MergeSemantics(
            child: Column(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 20),
                Text(
                  value,
                  maxLines: 1,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Signups extends StatelessWidget {
  const _Signups(this.days);

  final List<Json> days;

  @override
  Widget build(BuildContext context) {
    final counts = [for (final d in days) (d['n'] as num?)?.toInt() ?? 0];
    final top = counts.fold(1, math.max);
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Inscriptions par jour : ${counts.join(', ')}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, Spacing.s, 26, Spacing.s),
        child: SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              for (final count in counts)
                Expanded(
                  child: Container(
                    height: 4 + 68 * count / top,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: count == 0 ? 0.25 : 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
