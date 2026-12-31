import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/large_text.dart';
import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import '../people/presentation/nearby_switch.dart';
import '../settings/preferences.dart';
import '../settings/presentation/settings_widgets.dart';
import 'account_repository.dart';
import 'failure_message.dart';

class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  Privacy? _privacy;
  var _blocked = <Person>[];
  AuthFailureReason? _failure;

  AccountRepository get _repository => ref.read(accountRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final privacy = await _repository.privacy();
      final blocked = await _repository.blocked();
      if (!mounted) return;
      setState(() {
        _privacy = privacy;
        _blocked = blocked;
      });
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _failure = error.reason);
    }
  }

  /// Shows the server's answer: the screen never claims an unsaved setting.
  Future<void> _change(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  Future<void> _set(String key, Object value) => _change(() async {
    final privacy = await _repository.setPrivacy(key, value);
    if (mounted) setState(() => _privacy = privacy);
  });

  Widget _unblock(Person person) => TextButton(
    onPressed: () => _change(() async {
      await _repository.unblock(person.username);
      await _load();
    }),
    child: Text(AppLocalizations.of(context).unblock),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final privacy = _privacy;
    final labels = {
      'discoverableBy': l10n.privacyDiscoverable,
      'invitableBy': l10n.privacyInvitable,
      'avatarVisibility': l10n.privacyAvatar,
      'bioVisibility': l10n.privacyBio,
      'presenceVisibility': l10n.privacyPresence,
      'storyVisibility': l10n.privacyStories,
      'readReceipts': l10n.privacyReadReceipts,
      'typingIndicator': l10n.privacyTyping,
      'profileCapture': l10n.captureProfile,
    };
    final audiences = {
      Audience.everyone: l10n.audienceEveryone,
      Audience.contacts: l10n.audienceContacts,
      Audience.nobody: l10n.audienceNobody,
    };
    final failure = _failure;
    final local = ref.watch(preferencesProvider);
    void setLocal(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);

    return BrandScaffold(
      title: Text(l10n.menuPrivacy),
      body: failure != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(failureMessage(l10n, failure)),
                  const SizedBox(height: Spacing.m),
                  FilledButton(onPressed: _load, child: Text(l10n.retry)),
                ],
              ),
            )
          : privacy == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: Spacing.m),
              children: [
                for (final key in Privacy.audienceKeys)
                  if (key != 'invitableBy' && key != 'storyVisibility') ...[
                    _AudienceTile(
                      label: labels[key]!,
                      value: privacy.audience(key),
                      audiences: audiences,
                      onChanged: (value) => _set(key, value.name),
                    ),
                    if (key == 'presenceVisibility')
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Text(
                          l10n.presenceHint,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                const NearbySwitch(),
                // Statuses go from this device to chosen contacts.
                ListTile(
                  title: Text(l10n.privacyStories),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.statusAudience),
                ),
                for (final key in Privacy.switchKeys)
                  SwitchListTile(
                    title: Text(labels[key]!),
                    value: privacy.enabled(key),
                    onChanged: (value) => _set(key, value),
                  ),
                ListTile(
                  leading: const Icon(Icons.folder_shared_outlined),
                  title: Text(l10n.myData),
                  subtitle: Text(l10n.myDataSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.myData),
                ),
                const Divider(),
                SectionTitle(l10n.tabGroups),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(l10n.whoAddsMe),
                ),
                RadioGroup<Audience>(
                  groupValue: privacy.audience('invitableBy'),
                  onChanged: (value) {
                    if (value != null) _set('invitableBy', value.name);
                  },
                  child: Column(
                    children: [
                      for (final (audience, hint) in [
                        (Audience.everyone, l10n.addedDirectly),
                        (Audience.contacts, l10n.addedByInvitation),
                        (Audience.nobody, l10n.addedNever),
                      ])
                        RadioListTile(
                          value: audience,
                          title: Text(audiences[audience]!),
                          subtitle: Text(hint),
                        ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: Text(l10n.groupReadReceipts),
                  subtitle: privacy.enabled('readReceipts')
                      ? null
                      : Text(l10n.needsGeneralSetting),
                  value:
                      privacy.enabled('readReceipts') &&
                      local.groupReadReceipts,
                  onChanged: privacy.enabled('readReceipts')
                      ? (on) => setLocal(local.copyWith(groupReadReceipts: on))
                      : null,
                ),
                SwitchListTile(
                  title: Text(l10n.groupTyping),
                  subtitle: privacy.enabled('typingIndicator')
                      ? null
                      : Text(l10n.needsGeneralSetting),
                  value:
                      privacy.enabled('typingIndicator') && local.groupTyping,
                  onChanged: privacy.enabled('typingIndicator')
                      ? (on) => setLocal(local.copyWith(groupTyping: on))
                      : null,
                ),
                const Divider(),
                ListTile(
                  title: Text(
                    l10n.blockedAccounts,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: _blocked.isEmpty ? Text(l10n.noBlocked) : null,
                ),
                for (final person in _blocked) ...[
                  ListTile(
                    title: Text(person.displayName),
                    subtitle: Text('@${person.username}'),
                    trailing: largeText(context) ? null : _unblock(person),
                  ),
                  if (largeText(context))
                    Align(
                      alignment: Alignment.centerRight,
                      child: _unblock(person),
                    ),
                ],
              ],
            ),
    );
  }
}

class _AudienceTile extends StatelessWidget {
  const _AudienceTile({
    required this.label,
    required this.value,
    required this.audiences,
    required this.onChanged,
  });

  final String label;
  final Audience value;
  final Map<Audience, String> audiences;
  final ValueChanged<Audience> onChanged;

  @override
  Widget build(BuildContext context) {
    final large = largeText(context);
    final choice = DropdownButton<Audience>(
      value: value,
      isExpanded: large,
      itemHeight: null,
      underline: const SizedBox.shrink(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
      items: [
        for (final entry in audiences.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
    );
    return ListTile(
      title: Text(label),
      subtitle: large ? choice : null,
      trailing: large ? null : choice,
    );
  }
}
