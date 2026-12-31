// Speaking as "Équipe GudVib" or "Annonces": the conversation, and statuses.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/menu_font.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import '../channels/channels_repository.dart';
import '../channels/channels_screens.dart';
import '../media/presentation/pick_media.dart';
import '../official/official.dart';
import '../stories/presentation/text_status_editor.dart';
import 'admin_widgets.dart';

final _adminAccountProvider = FutureProvider.autoDispose<Channel?>(
  (ref) async => ref.watch(channelsRepositoryProvider)?.adminAccount(),
);

class AdminOfficialScreen extends ConsumerStatefulWidget {
  const AdminOfficialScreen(this.kind, {super.key});

  final String kind;

  @override
  ConsumerState<AdminOfficialScreen> createState() => _AdminOfficialState();
}

class _AdminOfficialState extends ConsumerState<AdminOfficialScreen> {
  var _days = 1;
  var _busy = false;

  ChannelsRepository get _repository => ref.read(channelsRepositoryProvider)!;

  /// Does it and says how it went.
  Future<bool> _do(Future<void> Function() call, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    var worked = false;
    try {
      await call();
      worked = true;
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.status == 413
                ? 'Fichier trop lourd.'
                : 'Le serveur n’a pas accepté. Réessayez.',
          ),
        ),
      );
    } on UnsupportedError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('${error.message}')));
    }
    if (mounted) {
      ref.invalidate(officialStatusesProvider);
      setState(() => _busy = false);
    }
    return worked;
  }

  Future<void> _textStatus(String channel) async {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => TextStatusEditor(
          unrestricted: true,
          onPublish: (draft) => _do(
            () => _repository.publish(
              channel,
              draft.text,
              signed: false,
              comments: false,
              statusDays: _days,
              style: (
                background: draft.background,
                font: draft.font,
                effect: draft.effect.name,
                motion: draft.motion.name,
              ),
            ),
            'Statut publié.',
          ),
        ),
      ),
    );
  }

  Future<void> _fileStatus(String channel) async {
    final picked = await composeMedia(context, status: true);
    if (picked == null || !mounted) return;
    await _do(() async {
      final media = await _repository.upload(picked.draft);
      await _repository.publish(
        channel,
        picked.caption,
        signed: false,
        comments: false,
        media: media,
        statusDays: _days,
      );
    }, 'Statut publié.');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = widget.kind;
    final channel = kind == officialAdmin
        ? ref.watch(_adminAccountProvider).value
        : ref
              .watch(officialChannelsProvider)
              .where((c) => c.official == kind)
              .firstOrNull;
    final statuses = [
      for (final s in ref.watch(officialStatusesProvider).value ?? const [])
        if (s.official == kind) s,
    ];
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(officialName(kind)),
      body: MenuFont(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
          children: [
            Center(child: OfficialAvatar(kind, radius: 40)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(
                kind == officialAdmin
                    ? 'Tous les utilisateurs voient ces statuts.'
                    : kind == officialAds
                    ? 'Tous les utilisateurs voient ces publicités. Elles ne '
                          'font pas sonner les téléphones.'
                    : 'Tous les utilisateurs reçoivent ces messages, avec une '
                          'notification.',
                textAlign: TextAlign.center,
              ),
            ),
            if (channel == null)
              const Nothing('Chargement… Vérifiez la connexion.')
            else ...[
              if (kind != officialAdmin) const Heading('Discussion'),
              if (kind != officialAdmin)
                Panel(
                  child: ListTile(
                    leading: const Icon(Icons.chat_bubble_outline),
                    title: const Text('Écrire un message'),
                    subtitle: const Text('Texte, photo, vidéo ou vocal'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        openFromSpaces(context, ref, ChannelScreen(channel.id)),
                  ),
                ),
              const Heading('Statut'),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('24 h')),
                    ButtonSegment(value: 3, label: Text('3 jours')),
                    ButtonSegment(value: 7, label: Text('7 jours')),
                  ],
                  selected: {_days},
                  onSelectionChanged: (chosen) =>
                      setState(() => _days = chosen.first),
                ),
              ),
              Panel(
                child: Column(
                  children: [
                    ListTile(
                      enabled: !_busy,
                      leading: const Icon(Icons.text_fields),
                      title: const Text('Statut texte'),
                      onTap: () => _textStatus(channel.id),
                    ),
                    ListTile(
                      enabled: !_busy,
                      leading: const Icon(Icons.photo_library_outlined),
                      title: const Text('Photo ou vidéo'),
                      onTap: () => _fileStatus(channel.id),
                    ),
                    if (_busy) const LinearProgressIndicator(),
                  ],
                ),
              ),
              if (statuses.isNotEmpty) const Heading('En ligne'),
              for (final status in statuses)
                Panel(
                  child: ListTile(
                    title: Text(
                      status.text.isEmpty ? 'Photo ou vidéo' : status.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      'Vu par ${number(status.views ?? 0)} · '
                      'jusqu’au ${day(context, status.until.toIso8601String())}',
                    ),
                    trailing: IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirm(
                          context,
                          'Retirer ce statut ?',
                          'Retirer',
                        )) {
                          if (!mounted) return;
                          await _do(
                            () => _repository.deletePost(channel.id, status.id),
                            'Statut retiré.',
                          );
                        }
                      },
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
