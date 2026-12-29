import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../settings/presentation/settings_widgets.dart';
import 'admin_parts.dart';
import 'admin_repository.dart';

String reportReason(AppLocalizations l10n, String code) => switch (code) {
  'spam' => 'Spam',
  'harassment' || 'abuse' => l10n.adminReasonAbuse,
  'impersonation' => l10n.adminReasonImpersonation,
  'illegal_content' || 'illegal' => l10n.adminReasonIllegal,
  'sexual' => l10n.adminReasonSexual,
  'violence' => l10n.adminReasonViolence,
  _ => l10n.reportOther,
};

/// A card with a few lines and the decisions under them.
class _Case extends StatelessWidget {
  const _Case({
    required this.title,
    required this.lines,
    required this.actions,
    this.tag,
  });

  final String title;
  final List<String> lines;
  final List<Widget> actions;
  final Widget? tag;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.s,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          for (final line in lines)
            if (line.isNotEmpty) Text(line),
          if (tag != null) Align(alignment: Alignment.centerLeft, child: tag),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: Spacing.s,
            children: actions,
          ),
        ],
      ),
    ),
  );
}

/// What people reported, oldest first.
class AdminReports extends StatelessWidget {
  const AdminReports({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminReports,
      path: 'admin/reports',
      builder: (context, data, act) {
        final accounts = data.rows('accounts');
        final channels = data.rows('channels');
        if (accounts.isEmpty && channels.isEmpty) return const [AdminEmpty()];
        return [
          if (accounts.isNotEmpty) SectionTitle(l10n.adminAccounts),
          for (final r in accounts)
            _Case(
              title:
                  '@${r.text('reported')} · ${reportReason(l10n, r.text('reason'))}',
              lines: [
                r.text('details'),
                l10n.adminReportedBy(r.text('reporter'), r.day('createdAt')),
              ],
              tag: r.text('reportedStatus') == 'suspended'
                  ? AdminTag(l10n.adminSuspended, alert: true)
                  : null,
              actions: [
                TextButton(
                  onPressed: () => act(
                    (repository) => repository.post(
                      'admin/reports/accounts/${r.text('id')}',
                      {'decision': 'dismissed'},
                    ),
                  ),
                  child: Text(l10n.adminDismiss),
                ),
                FilledButton(
                  onPressed: () async {
                    final suspend = r.text('reportedStatus') == 'active';
                    if (!await adminConfirm(
                      context,
                      l10n.adminSuspendAsk('@${r.text('reported')}'),
                    )) {
                      return;
                    }
                    await act((repository) async {
                      if (suspend) {
                        await repository.post(
                          'admin/users/${r.text('reportedId')}/suspend',
                        );
                      }
                      await repository.post(
                        'admin/reports/accounts/${r.text('id')}',
                        {'decision': 'actioned'},
                      );
                    });
                  },
                  child: Text(l10n.adminSuspend),
                ),
              ],
            ),
          if (channels.isNotEmpty) SectionTitle(l10n.adminChannels),
          for (final r in channels)
            _Case(
              title:
                  '${r.text('channel')} · ${reportReason(l10n, r.text('reason'))}',
              lines: [
                if (r.text('postText').isNotEmpty) '« ${r.text('postText')} »',
                r.day('createdAt'),
              ],
              actions: [
                TextButton(
                  onPressed: () => act(
                    (repository) => repository.post(
                      'admin/reports/channels/${r.text('id')}/resolve',
                    ),
                  ),
                  child: Text(l10n.adminDismiss),
                ),
                if (r.text('postId').isNotEmpty)
                  OutlinedButton(
                    onPressed: () async {
                      if (await adminConfirm(
                        context,
                        l10n.adminRemovePostAsk,
                      )) {
                        await act(
                          (repository) => repository.delete(
                            'admin/posts/${r.text('postId')}',
                          ),
                        );
                      }
                    },
                    child: Text(l10n.adminRemovePost),
                  ),
                FilledButton(
                  onPressed: () async {
                    if (await adminConfirm(
                      context,
                      l10n.adminSuspendAsk(r.text('channel')),
                    )) {
                      await act((repository) async {
                        await repository.patch(
                          'admin/channels/${r.text('channelId')}',
                          {'suspended': true},
                        );
                        await repository.post(
                          'admin/reports/channels/${r.text('id')}/resolve',
                        );
                      });
                    }
                  },
                  child: Text(l10n.adminSuspend),
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// The public channels: the blue badge, and suspension.
class AdminChannels extends StatelessWidget {
  const AdminChannels({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminChannels,
      path: 'admin/channels',
      builder: (context, data, act) {
        final channels = data.rows('items');
        if (channels.isEmpty) return const [AdminEmpty()];
        return [
          for (final c in channels)
            _Case(
              title: c.text('name'),
              lines: [
                [
                  if (c.text('handle').isNotEmpty) '@${c.text('handle')}',
                  l10n.memberCount(c.number('subscribers')),
                  l10n.adminPostCount(c.number('posts')),
                ].join(' · '),
              ],
              tag: c.flag('suspended')
                  ? AdminTag(l10n.adminSuspended, alert: true)
                  : c.number('reports') > 0
                  ? AdminTag(
                      l10n.adminReportCount(c.number('reports')),
                      alert: true,
                    )
                  : null,
              actions: [
                FilterChip(
                  avatar: const Icon(Icons.verified, size: 18),
                  label: Text(l10n.adminVerified),
                  selected: c.flag('verified'),
                  onSelected: (value) => act(
                    (r) => r.patch('admin/channels/${c.text('id')}', {
                      'verified': value,
                    }),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final suspend = !c.flag('suspended');
                    if (await adminConfirm(
                      context,
                      suspend
                          ? l10n.adminSuspendAsk(c.text('name'))
                          : l10n.adminReactivateAsk(c.text('name')),
                    )) {
                      await act(
                        (r) => r.patch('admin/channels/${c.text('id')}', {
                          'suspended': suspend,
                        }),
                      );
                    }
                  },
                  child: Text(
                    c.flag('suspended')
                        ? l10n.adminReactivate
                        : l10n.adminSuspend,
                  ),
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// Messages sent to the team from « Aide & Support ».
class AdminSupport extends StatelessWidget {
  const AdminSupport({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminSupport,
      path: 'admin/support',
      builder: (context, data, act) {
        final items = data.rows('items');
        if (items.isEmpty) return const [AdminEmpty()];
        return [
          for (final s in items)
            _Case(
              title:
                  '@${s.text('username')} · ${supportCategory(l10n, s.text('category'))}',
              lines: [
                s.text('request'),
                if (s.text('reply').isNotEmpty) '↳ ${s.text('reply')}',
                s.day('createdAt'),
              ],
              tag: s.flag('closed') ? AdminTag(l10n.adminClosed) : null,
              actions: [
                if (!s.flag('closed'))
                  TextButton(
                    onPressed: () => act(
                      (r) => r.post('admin/support/${s.text('id')}/close'),
                    ),
                    child: Text(l10n.adminClose),
                  ),
                FilledButton(
                  onPressed: () async {
                    final reply = await showDialog<String>(
                      context: context,
                      builder: (context) => const _ReplyDialog(),
                    );
                    if (reply != null) {
                      await act(
                        (r) => r.post('admin/support/${s.text('id')}/reply', {
                          'reply': reply,
                        }),
                      );
                    }
                  },
                  child: Text(l10n.adminReply),
                ),
              ],
            ),
        ];
      },
    );
  }
}

String supportCategory(AppLocalizations l10n, String code) => switch (code) {
  'help' => l10n.categoryHelp,
  'bug' => l10n.categoryBug,
  'idea' => l10n.categoryIdea,
  _ => l10n.reportOther,
};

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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminReply),
      content: TextField(
        controller: _reply,
        autofocus: true,
        maxLength: 2000,
        minLines: 3,
        maxLines: 8,
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _reply.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reply.text.trim()),
          child: Text(l10n.send),
        ),
      ],
    );
  }
}
