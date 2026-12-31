import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../data/chat_models.dart';

/// Where to forward: my status, and as many conversations as wanted.
typedef ForwardTo = ({bool status, List<String> chats});

/// "Forward to…": my status first, then those I write to most, then the rest
/// by their latest message.
class ForwardScreen extends ConsumerStatefulWidget {
  const ForwardScreen({
    required this.chats,
    required this.statusAllowed,
    required this.audience,
    super.key,
  });

  /// Those I may write to.
  final List<Conversation> chats;

  /// Text, photos, videos and voice notes can become a status.
  final bool statusAllowed;

  /// Who sees my statuses, said under "My status".
  final String audience;

  @override
  ConsumerState<ForwardScreen> createState() => _ForwardScreenState();
}

class _ForwardScreenState extends ConsumerState<ForwardScreen> {
  final _chosen = <String>{};
  var _status = false;

  /// Null when not searching.
  String? _search;

  static DateTime _last(Conversation chat) =>
      chat.messages.lastOrNull?.sentAt ?? DateTime(0);

  Widget _mark(bool on) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? scheme.primary : null,
        border: Border.all(
          width: 2,
          color: on ? scheme.primary : scheme.outline,
        ),
      ),
      child: on ? Icon(Icons.check, size: 16, color: scheme.onPrimary) : null,
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

  Widget _row(Conversation chat) {
    final on = _chosen.contains(chat.id);
    void toggle() => setState(() {
      if (!_chosen.remove(chat.id)) _chosen.add(chat.id);
    });
    return Semantics(
      checked: on,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
        leading: Avatar(
          chat.displayName,
          radius: 24,
          photo: false,
          group: chat.isGroup,
          image: chat.isGroup
              ? chat.photoBytes
              : ref.watch(avatarProvider(chat.username)).value,
        ),
        title: Text(
          chat.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: chat.isGroup
            ? Text(
                chat.members.values.map((m) => m.displayName).join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            : null,
        trailing: _mark(on),
        onTap: toggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final search = _search?.toLowerCase();
    final byTime = [...widget.chats]
      ..sort((a, b) => _last(b).compareTo(_last(a)));
    final found = search == null || search.isEmpty
        ? byTime
        : [
            for (final chat in byTime)
              if (chat.displayName.toLowerCase().contains(search) ||
                  chat.username.toLowerCase().contains(search))
                chat,
          ];
    // Those with the most messages kept here, when there is enough to sort.
    final frequent = search == null && widget.chats.length > 5
        ? ([
                ...byTime,
              ]..sort((a, b) => b.messages.length.compareTo(a.messages.length)))
              .take(5)
              .toList()
        : const <Conversation>[];
    final recent = [
      for (final chat in found)
        if (!frequent.contains(chat)) chat,
    ];
    final names = [
      if (_status) l10n.myStatus,
      for (final chat in widget.chats)
        if (_chosen.contains(chat.id)) chat.displayName,
    ];
    return Scaffold(
      appBar: AppBar(
        title: _search == null
            ? Text(l10n.forwardTo)
            : TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: l10n.search,
                  border: InputBorder.none,
                ),
              ),
        actions: [
          IconButton(
            tooltip: _search == null ? l10n.search : l10n.close,
            icon: Icon(_search == null ? Icons.search : Icons.close),
            onPressed: () =>
                setState(() => _search = _search == null ? '' : null),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: [
                  if (widget.statusAllowed && _search == null)
                    Semantics(
                      checked: _status,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: Spacing.m,
                        ),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [scheme.primary, scheme.tertiary],
                            ),
                          ),
                          child: Icon(
                            Icons.add_circle_outline,
                            color: scheme.onPrimary,
                          ),
                        ),
                        title: Text(
                          l10n.myStatus,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(widget.audience),
                        trailing: _mark(_status),
                        onTap: () => setState(() => _status = !_status),
                      ),
                    ),
                  if (frequent.isNotEmpty) ...[
                    _title(l10n.forwardFrequent),
                    for (final chat in frequent) _row(chat),
                  ],
                  if (recent.isNotEmpty) ...[
                    _title(l10n.forwardRecent),
                    for (final chat in recent) _row(chat),
                  ],
                  if (found.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(Spacing.l),
                      child: Text(
                        l10n.nothingFound,
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
            if (names.isNotEmpty)
              Material(
                color: scheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Spacing.m, 8, 8, 8),
                  child: Row(
                    spacing: Spacing.s,
                    children: [
                      Expanded(
                        child: Text(
                          names.join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          fixedSize: const Size(52, 52),
                        ),
                        tooltip: l10n.send,
                        icon: const Icon(Icons.send),
                        onPressed: () => Navigator.pop<ForwardTo>(context, (
                          status: _status,
                          chats: _chosen.toList(),
                        )),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
