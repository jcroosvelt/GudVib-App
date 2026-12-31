import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/studio_credit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/server_status_repository.dart';
import '../domain/server_status.dart';
import 'settings_widgets.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(appVersionProvider).value;
    final status = ref.watch(serverStatusProvider);

    final (IconData icon, String message) = status.when(
      skipLoadingOnRefresh: false,
      loading: () => (Icons.sync, l10n.serverChecking),
      data: (value) => switch (value) {
        ServerStatus.upToDate => (Icons.cloud_done_outlined, l10n.serverOk),
        ServerStatus.updateAvailable => (
          Icons.system_update,
          l10n.serverUpdateAvailable,
        ),
        ServerStatus.updateRequired => (
          Icons.warning_amber,
          l10n.serverUpdateRequired,
        ),
        ServerStatus.notConfigured => (
          Icons.cloud_off_outlined,
          l10n.serverNotConfigured,
        ),
      },
      error: (error, _) => error is ApiUnreachable
          ? (Icons.wifi_off, l10n.serverOffline)
          : (Icons.error_outline, l10n.serverError),
    );

    return BrandScaffold(
      title: Text(l10n.menuAbout),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.l),
        children: [
          Center(
            child: Image.asset(
              'assets/brand/mark.png',
              width: 112,
              height: 112,
              semanticLabel: 'GudVib',
            ),
          ),
          const SizedBox(height: Spacing.m),
          Center(child: Text(l10n.tagline)),
          _Words(l10n.aboutIntro),
          SectionTitle(l10n.aboutDoes),
          for (final (icon, title, text) in [
            (Icons.chat_bubble_outline, l10n.aboutChats, l10n.aboutChatsText),
            (Icons.groups_outlined, l10n.aboutGroups, l10n.aboutGroupsText),
            (Icons.circle_outlined, l10n.aboutStatuses, l10n.aboutStatusesText),
            (Icons.call_outlined, l10n.aboutCalls, l10n.aboutCallsText),
            (
              Icons.person_search_outlined,
              l10n.aboutPeople,
              l10n.aboutPeopleText,
            ),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(text),
            ),
          SectionTitle(l10n.aboutPrivacy),
          _Words(l10n.aboutPrivacyText),
          SectionTitle(l10n.premium),
          _Words(l10n.aboutPremiumText),
          _Words(l10n.aboutHelp),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.public),
            title: Text(l10n.aboutSite),
            subtitle: const Text('gudvib-app.vercel.app'),
            onTap: () => launchUrl(
              Uri.parse('https://gudvib-app.vercel.app'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tag),
            title: Text(l10n.aboutVersion),
            subtitle: Text(version ?? '—'),
          ),
          ListTile(
            leading: Icon(icon),
            title: Text(l10n.aboutServer),
            subtitle: Text(message),
          ),
          if (status.hasError && !status.isLoading)
            Center(
              child: OutlinedButton.icon(
                onPressed: () => ref.invalidate(serverStatusProvider),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.licenses),
            onTap: () =>
                showLicensePage(context: context, applicationName: 'GudVib'),
          ),
          const SizedBox(height: Spacing.l),
          const Center(child: StudioCredit()),
        ],
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(26, Spacing.s, 26, Spacing.s),
    child: Text(text),
  );
}
