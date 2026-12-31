// The administration's front page: how the platform is doing today, and the
// door to each part of it.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import 'admin_accounts.dart';
import '../official/official.dart';
import 'admin_money.dart';
import 'admin_official.dart';
import 'admin_platform.dart';
import 'admin_releases.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminPage(
    title: 'Administration',
    path: 'overview',
    builder: _overview,
  );
}

String _size(num bytes) {
  if (bytes >= 1e9) return '${(bytes / 1e9).toStringAsFixed(1)} Go';
  return '${(bytes / 1e6).round()} Mo';
}

List<Widget> _overview(BuildContext context, WidgetRef ref, Json data) {
  num value(String key) => data[key] as num? ?? 0;
  final scheme = Theme.of(context).colorScheme;

  Widget figure(String label, String amount) => Panel(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          amount,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
      ],
    ),
  );

  Widget pair(Widget left, Widget right) => Row(
    spacing: Spacing.s,
    children: [
      Expanded(child: left),
      Expanded(child: right),
    ],
  );

  Widget door(IconData icon, String title, Widget screen, [String? count]) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: count == null
            ? const Icon(Icons.chevron_right)
            : Badge(label: Text(count), child: const Icon(Icons.chevron_right)),
        onTap: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (context) => screen));
          ref.invalidate(adminPageProvider);
        },
      );

  final days = itemsOf(data, 'days');
  final top = days.fold<int>(
    1,
    (most, d) => math.max(most, (d['accounts'] as num? ?? 0).toInt()),
  );
  final reports = value('openReports').toInt();

  return [
    pair(
      figure('Comptes', number(value('accounts'))),
      figure('Actifs aujourd’hui', number(value('activeToday'))),
    ),
    pair(
      figure('Nouveaux en 7 jours', number(value('newAccounts'))),
      figure('Actifs sur 7 jours', number(value('activeWeek'))),
    ),
    pair(
      figure('Abonnés Premium', number(value('premium'))),
      figure('HTG reçus en 30 jours', number(value('revenueMonth'))),
    ),
    const Heading('Inscriptions sur 14 jours'),
    Panel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: Column(
        children: [
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                for (final d in days)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${day(context, d['day'])} : ${d['accounts']} compte(s)',
                      child: Container(
                        height: 3 + 89 * (d['accounts'] as num? ?? 0) / top,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (days.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final d in [days.first, days.last])
                    Text(
                      day(context, d['day']),
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
    const Heading('Écrire à tout le monde'),
    Panel(
      child: Column(
        children: [
          for (final (kind, detail) in const [
            (officialTeam, 'Message ou statut, au nom de l’équipe'),
            (officialAds, 'Publicités, en discussion et en statut'),
            (officialAdmin, 'Statut ; on écrit à une personne depuis Comptes'),
          ])
            ListTile(
              leading: OfficialAvatar(kind, radius: 20),
              title: Row(
                spacing: 4,
                children: [
                  Flexible(child: Text(officialName(kind))),
                  const OfficialBadge(),
                ],
              ),
              subtitle: Text(detail),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => AdminOfficialScreen(kind),
                ),
              ),
            ),
        ],
      ),
    ),
    const Heading('Gérer'),
    Panel(
      child: Column(
        children: [
          door(Icons.people_outline, 'Comptes', const AdminUsersScreen()),
          door(
            Icons.flag_outlined,
            'Signalements',
            const AdminReportsScreen(),
            reports == 0 ? null : '$reports',
          ),
          door(
            Icons.campaign_outlined,
            'Canaux et groupes',
            const AdminChannelsScreen(),
          ),
          door(
            Icons.workspace_premium_outlined,
            'Premium, prix et codes',
            const AdminMoneyScreen(),
          ),
          door(
            Icons.notifications_active_outlined,
            'Bandeau d’information',
            const AdminAnnouncementsScreen(),
          ),
          door(
            Icons.system_update,
            'Versions de l’application',
            const AdminReleasesScreen(),
          ),
          door(Icons.tune, 'Réglages et services', const AdminSettingsScreen()),
          door(Icons.history, 'Journal', const AdminJournalScreen()),
        ],
      ),
    ),
    const Heading('En ce moment'),
    Panel(
      child: Column(
        children: [
          for (final (label, amount) in [
            ('Directs en cours', number(value('livesNow'))),
            ('Appels aujourd’hui', number(value('callsToday'))),
            ('Canaux', number(value('channels'))),
            ('Groupes publics', number(value('groups'))),
            ('Fichiers chiffrés en attente', _size(value('storageBytes'))),
            ('Comptes suspendus', number(value('suspended'))),
            ('HTG reçus en tout', number(value('revenue'))),
          ])
            ListTile(
              dense: true,
              title: Text(label),
              trailing: Text(
                amount,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    ),
    Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        'Les messages restent chiffrés : l’administration ne peut pas les lire.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
    ),
  ];
}
