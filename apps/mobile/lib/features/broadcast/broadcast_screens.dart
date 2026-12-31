import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';
import '../account/avatars.dart';
import '../chats/chats_controller.dart';
import '../contacts/presentation/my_contacts_screen.dart';
import 'broadcasts.dart';

const _name = 'Broadcast';

void _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

/// My broadcasts.
class BroadcastsScreen extends ConsumerWidget {
  const BroadcastsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lists = ref.watch(broadcastsProvider);
    return BrandScaffold(
      leading: const BackButton(),
      title: const Text(_name),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _push(context, const _NewBroadcast()),
        icon: const Icon(Icons.add),
        label: Text(l10n.broadcastNew),
      ),
      body: lists.isEmpty
          ? EmptyState(
              icon: Icons.campaign_outlined,
              title: _name,
              body: l10n.broadcastHint,
            )
          : ListView(
              padding: const EdgeInsets.only(top: Spacing.m, bottom: 88),
              children: [
                for (final list in lists)
                  ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.campaign)),
                    title: Text(list.name),
                    subtitle: Text(l10n.memberCount(list.members.length)),
                    onTap: () => _push(context, _BroadcastChat(list.id)),
                  ),
              ],
            ),
    );
  }
}

class _NewBroadcast extends ConsumerStatefulWidget {
  const _NewBroadcast();

  @override
  ConsumerState<_NewBroadcast> createState() => _NewBroadcastState();
}

class _NewBroadcastState extends ConsumerState<_NewBroadcast> {
  final _title = TextEditingController();
  final _chosen = <String>{};

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    final navigator = Navigator.of(context);
    await ref
        .read(broadcastsProvider.notifier)
        .save(
          Broadcast(
            id: '${DateTime.now().microsecondsSinceEpoch}',
            name: title.isEmpty ? _name : title,
            members: _chosen.toList(),
          ),
        );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final contacts = ref.watch(contactsProvider);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.broadcastNew),
      floatingActionButton: _chosen.isEmpty
          ? null
          : FloatingActionButton(
              tooltip: l10n.broadcastNew,
              onPressed: _create,
              child: const Icon(Icons.check),
            ),
      body: ListView(
        padding: const EdgeInsets.only(top: Spacing.m, bottom: 88),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: TextField(
              textCapitalization: TextCapitalization.sentences,
              controller: _title,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: l10n.broadcastName,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: Text('${_chosen.length} / $maxBroadcast'),
          ),
          ...contacts.when(
            data: (list) => [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(l10n.contactsEmpty, textAlign: TextAlign.center),
                ),
              for (final contact in list)
                CheckboxListTile(
                  value: _chosen.contains(contact.username),
                  secondary: PersonAvatar(
                    contact.username,
                    contact.displayName,
                  ),
                  title: Text(contact.displayName),
                  subtitle: Text('@${contact.username}'),
                  onChanged: (on) => setState(() {
                    if (on != true) {
                      _chosen.remove(contact.username);
                    } else if (_chosen.length < maxBroadcast) {
                      _chosen.add(contact.username);
                    }
                  }),
                ),
            ],
            error: (_, _) => [
              TextButton(
                onPressed: () => ref.invalidate(contactsProvider),
                child: Text(l10n.retry),
              ),
            ],
            loading: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }
}

class _BroadcastChat extends ConsumerStatefulWidget {
  const _BroadcastChat(this.id);

  final String id;

  @override
  ConsumerState<_BroadcastChat> createState() => _BroadcastChatState();
}

class _BroadcastChatState extends ConsumerState<_BroadcastChat> {
  final _text = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(Broadcast list) async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chats = ref.read(chatsProvider.notifier);
    final lists = ref.read(broadcastsProvider.notifier);
    if (ref.read(chatsProvider).messaging == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.encryptionUnavailable)),
      );
      return;
    }
    setState(() => _sending = true);
    var reached = 0;
    for (final username in list.members) {
      try {
        await chats.send(await chats.open(username), text);
        reached++;
      } catch (_) {
        // One person out of reach does not stop the others.
      }
    }
    if (reached > 0) {
      final sent = [...list.sent, (text, DateTime.now())];
      await lists.save(
        Broadcast(
          id: list.id,
          name: list.name,
          members: list.members,
          sent: sent.length > 50 ? sent.sublist(sent.length - 50) : sent,
        ),
      );
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.broadcastSent(reached, list.members.length))),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (reached > 0) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final times = MaterialLocalizations.of(context);
    final list = ref
        .watch(broadcastsProvider)
        .where((b) => b.id == widget.id)
        .firstOrNull;
    if (list == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(list.name),
            Text(
              l10n.memberCount(list.members.length),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.deleteForMe,
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              final lists = ref.read(broadcastsProvider.notifier);
              context.pop();
              lists.remove(list.id);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                reverse: true,
                padding: const EdgeInsets.all(Spacing.m),
                children: [
                  for (final (text, at) in list.sent.reversed)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '$text\n'
                          '${times.formatShortDate(at)} '
                          '${times.formatTimeOfDay(TimeOfDay.fromDateTime(at))}',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.s),
              child: Row(
                spacing: Spacing.s,
                children: [
                  Expanded(
                    child: TextField(
                      textCapitalization: TextCapitalization.sentences,
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: l10n.yourMessage,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: l10n.reportSend,
                    onPressed: _sending ? null : () => _send(list),
                    icon: _sending
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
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
