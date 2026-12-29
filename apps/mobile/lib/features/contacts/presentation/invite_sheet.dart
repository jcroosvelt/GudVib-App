import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../auth/auth_controller.dart';

/// Where someone invited finds GudVib.
const inviteSite = 'https://gudvib-app.vercel.app';

/// Shows my invitation card, to share or copy.
Future<void> invite(BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const InviteSheet(),
    );

class InviteSheet extends ConsumerStatefulWidget {
  const InviteSheet({super.key});

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  var _copied = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final account = auth is SignedIn ? auth.account : null;
    final username = account?.username ?? 'gudvib';
    final message = '${l10n.inviteText(username)}\n$inviteSite';
    const white = TextStyle(color: Colors.white, fontFamily: 'Poppins');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, Spacing.m),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: brandGradient(Brightness.light),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 8,
                      children: [
                        Image.asset(
                          'assets/brand/mark.png',
                          height: 30,
                          excludeFromSemantics: true,
                        ),
                        Text(
                          'GudVib',
                          style: white.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.m),
                    PersonAvatar(
                      username,
                      account?.displayName ?? 'GudVib',
                      radius: 34,
                    ),
                    const SizedBox(height: Spacing.s),
                    Text(
                      account?.displayName ?? 'GudVib',
                      textAlign: TextAlign.center,
                      style: white.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('@$username', style: white),
                    const SizedBox(height: Spacing.m),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: QrImageView(
                          data: inviteSite,
                          size: 132,
                          semanticsLabel: inviteSite,
                        ),
                      ),
                    ),
                    const SizedBox(height: Spacing.s),
                    Text(
                      l10n.inviteScan,
                      textAlign: TextAlign.center,
                      style: white.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Spacing.m),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(text: message)),
              icon: const Icon(Icons.share),
              label: Text(l10n.inviteShare),
            ),
            const SizedBox(height: Spacing.s),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: message));
                if (mounted) setState(() => _copied = true);
              },
              icon: Icon(
                _copied ? Icons.check : Icons.link,
                color: _copied ? theme.colorScheme.primary : null,
              ),
              label: Text(_copied ? l10n.copied : l10n.inviteCopy),
            ),
          ],
        ),
      ),
    );
  }
}
