import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../account/account_repository.dart';
import '../account/failure_message.dart';
import '../../demo/demo_mode.dart';
import '../admin/my_requests_screen.dart';
import '../auth/data/auth_repository.dart';
import '../settings/presentation/settings_widgets.dart';

final privacyPolicy = Uri.parse(
  'https://gudvib-app.vercel.app/confidentialite.html',
);

/// Frequent questions, a message to the team and the privacy policy.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final questions = [
      (l10n.faqContactsQ, l10n.faqContactsA),
      (l10n.faqEncryptionQ, l10n.faqEncryptionA),
      (l10n.faqNotificationsQ, l10n.faqNotificationsA),
      (l10n.faqNewPhoneQ, l10n.faqNewPhoneA),
      (l10n.faqPinQ, l10n.faqPinA),
      (l10n.faqDeleteQ, l10n.faqDeleteA),
    ];
    Widget row(IconData icon, String label, VoidCallback onTap) =>
        SettingsRow(icon: icon, label: label, onTap: onTap);
    return SectionPage(
      title: l10n.menuHelp,
      children: [
        SectionTitle(l10n.faqTitle),
        for (final (question, answer) in questions)
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 26),
            childrenPadding: const EdgeInsets.fromLTRB(26, 0, 26, Spacing.m),
            expandedAlignment: Alignment.centerLeft,
            shape: const Border(),
            title: Text(
              question,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            children: [Text(answer)],
          ),
        const Divider(),
        row(
          Icons.mail_outline,
          l10n.contactUs,
          () => _openForm(context, 'help'),
        ),
        row(
          Icons.bug_report_outlined,
          l10n.reportProblem,
          () => _openForm(context, 'bug'),
        ),
        if (!ref.watch(demoModeProvider))
          row(
            Icons.mark_email_read_outlined,
            l10n.myRequests,
            () => openSection(context, const MyRequestsScreen()),
          ),
        row(Icons.description_outlined, l10n.privacyPolicy, () async {
          final messenger = ScaffoldMessenger.of(context);
          if (!await launchUrl(
            privacyPolicy,
            mode: LaunchMode.externalApplication,
          )) {
            await Clipboard.setData(ClipboardData(text: '$privacyPolicy'));
            messenger.showSnackBar(SnackBar(content: Text(l10n.copied)));
          }
        }),
        row(Icons.info_outline, l10n.menuAbout, () {
          final router = GoRouter.of(context);
          router.push(Routes.about);
        }),
      ],
    );
  }

  void _openForm(BuildContext context, String category) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => SupportForm(category)));
}

class SupportForm extends ConsumerStatefulWidget {
  const SupportForm(this.category, {super.key});

  final String category;

  @override
  ConsumerState<SupportForm> createState() => _SupportFormState();
}

class _SupportFormState extends ConsumerState<SupportForm> {
  final _message = TextEditingController();
  late var _category = widget.category;
  var _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _sending = true);
    try {
      await ref
          .read(accountRepositoryProvider)
          .support(_category, _message.text);
      messenger.showSnackBar(SnackBar(content: Text(l10n.messageSent)));
      navigator.pop();
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final categories = {
      'help': l10n.categoryHelp,
      'bug': l10n.categoryBug,
      'idea': l10n.categoryIdea,
      'other': l10n.reportOther,
    };
    return SectionPage(
      title: l10n.contactUs,
      children: [
        Padding(
          padding: const EdgeInsets.all(Spacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: Spacing.s,
                children: [
                  for (final entry in categories.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: _category == entry.key,
                      onSelected: (_) => setState(() => _category = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.m),
              TextField(
                controller: _message,
                maxLength: 2000,
                minLines: 5,
                maxLines: 10,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.yourMessage,
                  helperText: l10n.supportHint,
                  helperMaxLines: 3,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Spacing.m),
              FilledButton(
                onPressed: _sending || _message.text.trim().isEmpty
                    ? null
                    : _send,
                child: _sending
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.reportSend),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
