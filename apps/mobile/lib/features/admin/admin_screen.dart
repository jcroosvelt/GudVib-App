import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../settings/presentation/settings_widgets.dart';
import 'admin_accounts.dart';
import 'admin_moderation.dart';
import 'admin_news.dart';
import 'admin_parts.dart';
import 'admin_repository.dart';

/// The control room: the figures of the service, and a door to each duty.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminTitle,
      path: 'admin/overview',
      builder: (context, data, act) {
        // Read again on the way back: decisions change the figures.
        void open(Widget screen) {
          openSection(context, screen);
        }

        Widget door(
          IconData icon,
          String label,
          Widget screen, [
          int badge = 0,
        ]) => Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(icon),
            title: Text(label),
            trailing: badge > 0
                ? Badge.count(count: badge)
                : const Icon(Icons.chevron_right),
            onTap: () => open(screen),
          ),
        );

        return [
          _Pulse(
            attention: data.number('openReports') + data.number('openSupport'),
          ),
          const SizedBox(height: Spacing.m),
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - Spacing.s) / 2;
              Widget tile(String label, String value, [String? hint]) =>
                  SizedBox(
                    width: width,
                    child: _Figure(label: label, value: value, hint: hint),
                  );
              return Wrap(
                spacing: Spacing.s,
                runSpacing: Spacing.s,
                children: [
                  tile(
                    l10n.adminAccounts,
                    '${data.number('users')}',
                    l10n.adminNewToday(data.number('newToday')),
                  ),
                  tile(
                    l10n.adminActiveWeek,
                    '${data.number('activeWeek')}',
                    l10n.adminDeviceCount(data.number('devices')),
                  ),
                  tile(l10n.tabGroups, '${data.number('groups')}'),
                  tile(
                    l10n.adminChannels,
                    '${data.number('channels')}',
                    l10n.adminPostCount(data.number('posts')),
                  ),
                  tile(l10n.adminWaiting, '${data.number('waitingMessages')}'),
                  tile(
                    l10n.adminDatabase,
                    '${(data.number('databaseBytes') / (1024 * 1024)).toStringAsFixed(1)} Mo',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: Spacing.s),
          _Signups(days: data.rows('signups')),
          const SizedBox(height: Spacing.s),
          door(Icons.people_outline, l10n.adminAccounts, const AdminAccounts()),
          door(
            Icons.flag_outlined,
            l10n.adminReports,
            const AdminReports(),
            data.number('openReports'),
          ),
          door(
            Icons.campaign_outlined,
            l10n.adminChannels,
            const AdminChannels(),
          ),
          door(
            Icons.support_agent,
            l10n.adminSupport,
            const AdminSupport(),
            data.number('openSupport'),
          ),
          door(
            Icons.auto_awesome,
            l10n.adminAnnouncements,
            const AdminAnnouncements(),
          ),
          door(Icons.tune, l10n.adminSettings, const AdminSettings()),
          door(Icons.history, l10n.adminJournal, const AdminJournal()),
          const SizedBox(height: Spacing.m),
          OutlinedButton.icon(
            icon: const Icon(Icons.cleaning_services_outlined),
            label: Text(l10n.adminCleanUp),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await act((r) => r.post('admin/clean-up'));
              messenger.showSnackBar(
                SnackBar(content: Text(l10n.adminCleanedUp)),
              );
            },
          ),
          const SizedBox(height: Spacing.m),
          Text(
            l10n.adminPrivacyNote,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ];
      },
    );
  }
}

/// One glance: all is calm, or something waits.
class _Pulse extends StatelessWidget {
  const _Pulse({required this.attention});

  final int attention;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final calm = attention == 0;
    final color = calm ? const Color(0xFF0B8A6F) : const Color(0xFFD9600A);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.3)!],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        textColor: Colors.white,
        iconColor: Colors.white,
        leading: Icon(
          calm ? Icons.spa_outlined : Icons.notifications_active_outlined,
          size: 32,
        ),
        title: Text(
          calm ? l10n.adminAllCalm : l10n.adminAttention(attention),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
            Text(
              hint ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// New accounts of the last two weeks, one bar a day.
class _Signups extends StatelessWidget {
  const _Signups({required this.days});

  final List<AdminRow> days;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final top = days.fold(
      1,
      (m, d) => d.number('count') > m ? d.number('count') : m,
    );
    final total = days.fold(0, (sum, d) => sum + d.number('count'));
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.s,
          children: [
            Text(l10n.adminSignups(total)),
            SizedBox(
              height: 90,
              child: Row(
                children: [
                  for (final day in days)
                    Expanded(
                      child: Tooltip(
                        message: '${day.day('day')} : ${day.number('count')}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FractionallySizedBox(
                            alignment: Alignment.bottomCenter,
                            // A day without anyone still leaves a trace.
                            heightFactor:
                                0.04 + 0.96 * day.number('count') / top,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
