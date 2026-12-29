import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../settings/presentation/settings_widgets.dart';
import 'admin_parts.dart';
import 'admin_repository.dart';
import 'announcement_card.dart';

/// Messages shown to everyone, above their discussions.
class AdminAnnouncements extends ConsumerWidget {
  const AdminAnnouncements({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminAnnouncements,
      path: 'admin/announcements',
      builder: (context, data, act) => [
        FilledButton.icon(
          icon: const Icon(Icons.add),
          label: Text(l10n.adminNewAnnouncement),
          onPressed: () async {
            final body = await Navigator.of(context).push<AdminRow>(
              MaterialPageRoute(builder: (_) => const _Composer()),
            );
            if (body == null) return;
            await act((r) => r.post('admin/announcements', body));
            ref.invalidate(announcementsProvider);
          },
        ),
        const SizedBox(height: Spacing.m),
        if (data.rows('items').isEmpty) const AdminEmpty(),
        for (final a in data.rows('items'))
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.s),
            child: AnnouncementCard(
              title: a.text('title'),
              text: '${a.text('text')}\n${l10n.adminUntil(a.day('expiresAt'))}',
              level: a.text('level'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: l10n.adminWithdraw,
                onPressed: () async {
                  if (!await adminConfirm(context, l10n.adminWithdrawAsk)) {
                    return;
                  }
                  await act(
                    (r) => r.delete('admin/announcements/${a.text('id')}'),
                  );
                  ref.invalidate(announcementsProvider);
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Writing an announcement, seen as it will be shown.
class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  var _level = 'info';
  var _days = 7;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = _title.text.trim().isNotEmpty && _text.text.trim().isNotEmpty;
    final levels = {
      'info': l10n.adminLevelInfo,
      'warning': l10n.adminLevelWarning,
      'celebration': l10n.adminLevelParty,
    };
    return SectionPage(
      title: l10n.adminNewAnnouncement,
      children: [
        Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.m,
            children: [
              AnnouncementCard(
                title: _title.text.isEmpty ? l10n.adminFieldTitle : _title.text,
                text: _text.text.isEmpty ? l10n.yourMessage : _text.text,
                level: _level,
              ),
              TextField(
                controller: _title,
                maxLength: 80,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: l10n.adminFieldTitle),
              ),
              TextField(
                controller: _text,
                maxLength: 600,
                minLines: 3,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: l10n.yourMessage),
              ),
              Wrap(
                spacing: Spacing.s,
                children: [
                  for (final level in announcementLevels)
                    ChoiceChip(
                      avatar: Icon(announcementLook(level).icon, size: 18),
                      label: Text(levels[level]!),
                      selected: _level == level,
                      onSelected: (_) => setState(() => _level = level),
                    ),
                ],
              ),
              Wrap(
                spacing: Spacing.s,
                children: [
                  for (final days in const [1, 7, 30])
                    ChoiceChip(
                      label: Text(l10n.adminDays(days)),
                      selected: _days == days,
                      onSelected: (_) => setState(() => _days = days),
                    ),
                ],
              ),
              FilledButton(
                onPressed: ready
                    ? () => Navigator.pop<AdminRow>(context, {
                        'title': _title.text.trim(),
                        'text': _text.text.trim(),
                        'level': _level,
                        'days': _days,
                      })
                    : null,
                child: Text(l10n.adminPublish),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The switches of the service, and the versions it accepts.
class AdminSettings extends StatelessWidget {
  const AdminSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminSettings,
      path: 'admin/settings',
      builder: (context, data, act) {
        final switches = data['switches'] as AdminRow? ?? const {};
        Widget toggle(String key, String label, String hint) => SwitchListTile(
          title: Text(label),
          subtitle: Text(hint),
          value: switches.flag(key),
          onChanged: (value) async {
            // Closing is felt by everyone: it is asked first.
            if (value && !await adminConfirm(context, '$label ?')) return;
            await act((r) => r.patch('admin/settings', {key: value}));
          },
        );
        return [
          toggle(
            'signupsClosed',
            l10n.adminCloseSignups,
            l10n.adminCloseSignupsHint,
          ),
          toggle(
            'channelCreationClosed',
            l10n.adminCloseChannels,
            l10n.adminCloseChannelsHint,
          ),
          toggle(
            'publishingPaused',
            l10n.adminPausePosts,
            l10n.adminPausePostsHint,
          ),
          SectionTitle(l10n.adminVersions),
          for (final v in data.rows('versions'))
            ListTile(
              leading: Icon(switch (v.text('platform')) {
                'android' => Icons.android,
                'ios' => Icons.phone_iphone,
                _ => Icons.language,
              }),
              title: Text(v.text('platform')),
              subtitle: Text(
                l10n.adminVersionLine(
                  v.text('minimumVersion'),
                  v.text('latestVersion'),
                ),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final body = await showDialog<AdminRow>(
                  context: context,
                  builder: (_) => _VersionDialog(v),
                );
                if (body == null) return;
                await act(
                  (r) => r.put('admin/versions/${v.text('platform')}', body),
                );
              },
            ),
        ];
      },
    );
  }
}

class _VersionDialog extends StatefulWidget {
  const _VersionDialog(this.version);

  final AdminRow version;

  @override
  State<_VersionDialog> createState() => _VersionDialogState();
}

class _VersionDialogState extends State<_VersionDialog> {
  late final _minimum = TextEditingController(
    text: widget.version.text('minimumVersion'),
  );
  late final _latest = TextEditingController(
    text: widget.version.text('latestVersion'),
  );

  @override
  void dispose() {
    _minimum.dispose();
    _latest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shape = RegExp(r'^\d{1,5}\.\d{1,5}\.\d{1,5}$');
    final ready = shape.hasMatch(_minimum.text) && shape.hasMatch(_latest.text);
    return AlertDialog(
      title: Text(widget.version.text('platform')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _minimum,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: l10n.adminMinimumVersion),
          ),
          TextField(
            controller: _latest,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: l10n.adminLatestVersion),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: ready
              ? () => Navigator.pop<AdminRow>(context, {
                  'minimumVersion': _minimum.text,
                  'latestVersion': _latest.text,
                })
              : null,
          child: Text(l10n.adminConfirm),
        ),
      ],
    );
  }
}

/// Every decision taken, the newest first.
class AdminJournal extends StatelessWidget {
  const AdminJournal({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = {
      'user.suspended': l10n.adminDoneUserSuspended,
      'user.reactivated': l10n.adminDoneUserReactivated,
      'user.signed_out': l10n.adminDoneUserSignedOut,
      'report.actioned': l10n.adminDoneReportActioned,
      'report.dismissed': l10n.adminDoneReportDismissed,
      'report.resolved': l10n.adminDoneReportDismissed,
      'channel.verified': l10n.adminDoneChannelVerified,
      'channel.unverified': l10n.adminDoneChannelUnverified,
      'channel.suspended': l10n.adminDoneChannelSuspended,
      'channel.restored': l10n.adminDoneChannelRestored,
      'post.removed': l10n.adminDonePostRemoved,
      'support.answered': l10n.adminDoneSupportAnswered,
      'support.closed': l10n.adminDoneSupportClosed,
      'announcement.published': l10n.adminDoneAnnounced,
      'announcement.withdrawn': l10n.adminDoneWithdrawn,
      'switch.on': l10n.adminDoneSwitchOn,
      'switch.off': l10n.adminDoneSwitchOff,
      'version.changed': l10n.adminDoneVersion,
      'system.cleaned': l10n.adminCleanedUp,
    };
    return AdminPage(
      title: l10n.adminJournal,
      path: 'admin/audit',
      builder: (context, data, act) {
        final items = data.rows('items');
        if (items.isEmpty) return const [AdminEmpty()];
        return [
          for (final entry in items)
            ListTile(
              leading: const Icon(Icons.bolt_outlined),
              title: Text(
                actions[entry.text('action')] ?? entry.text('action'),
              ),
              subtitle: Text(
                [
                  entry.day('at'),
                  if (entry.text('admin').isNotEmpty) '@${entry.text('admin')}',
                ].join(' · '),
              ),
            ),
        ];
      },
    );
  }
}
