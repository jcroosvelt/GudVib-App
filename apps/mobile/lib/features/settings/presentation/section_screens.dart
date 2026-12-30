import 'package:flutter/foundation.dart' show kIsWeb;
// The lines written directly in French belong to features that are not
// connected yet: they only show in the demo.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../demo/demo_mode.dart';
import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/personal_details.dart';
import '../../auth/auth_controller.dart';
import '../../auth/presentation/pin_screen.dart';
import '../../chats/presentation/chat_options.dart';
import '../../lock/app_lock.dart';
import '../../lock/biometrics.dart';
import '../../lock/lock_screen.dart';
import '../../preview/preview_screens.dart';
import '../language.dart';
import '../preferences.dart';
import '../../chats/presentation/conversation_parts.dart';
import '../app_icon.dart';
import 'history_screen.dart';
import 'settings_widgets.dart';
import 'wallpaper_picker.dart';

/// Leaves the settings pages, then opens a screen of the router.
void _go(BuildContext context, String route) => context.push(route);

/// What one sets, gathered behind « Paramètres » in the menu.
class SettingsSection extends ConsumerWidget {
  const SettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    Widget row(IconData icon, String label, Widget screen) => SettingsRow(
      icon: icon,
      label: label,
      onTap: () => openSection(context, screen),
    );
    return SectionPage(
      title: l10n.menuSettings,
      children: [
        row(Icons.person_outline, l10n.account, const AccountSection()),
        row(Icons.lock_outline, l10n.privacySecurity, const PrivacySection()),
        SettingsRow(
          icon: Icons.notifications_none,
          label: l10n.menuNotifications,
          onTap: () => demo
              ? openSection(context, const NotificationsSection())
              : _go(context, Routes.notifications),
        ),
        row(Icons.chat_bubble_outline, l10n.tabChats, const ChatsSection()),
        row(Icons.palette_outlined, l10n.appearance, const AppearanceSection()),
        row(Icons.language, l10n.language, const LanguageSection()),
        SettingsRow(
          icon: Icons.sd_storage_outlined,
          label: l10n.menuStorage,
          onTap: () => demo
              ? openSection(context, const DataSection())
              : _go(context, Routes.storage),
        ),
        row(
          Icons.accessibility_new,
          l10n.accessibility,
          const AccessibilitySection(),
        ),
      ],
    );
  }
}

class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    // The private details are typed here and only here; the public profile
    // (name shown, pseudo, biography) from « Mon profil »; changing account is
    // at the foot of the menu.
    return SectionPage(
      title: l10n.account,
      children: [
        const PersonalDetailsRows(),
        if (!demo) ...[
          const Divider(),
          SettingsRow(
            icon: Icons.password,
            label: l10n.accountPin,
            onTap: () => changeAccountPin(context, ref),
          ),
          SettingsRow(
            icon: Icons.mark_email_read_outlined,
            label: l10n.accountRecovery,
            value: l10n.accountRecoveryHint,
            onTap: () => showDialog<void>(
              context: context,
              builder: (dialog) => AlertDialog(
                title: Text(l10n.accountRecovery),
                content: Text(l10n.accountRecoveryText),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text(MaterialLocalizations.of(dialog).okButtonLabel),
                  ),
                ],
              ),
            ),
          ),
        ],
        const Divider(),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          horizontalTitleGap: 22,
          leading: Icon(
            Icons.logout,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(
            l10n.menuSignOut,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            ref.read(authProvider.notifier).signOut();
          },
        ),
      ],
    );
  }
}

Future<void> _open(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

class ChatsSection extends ConsumerWidget {
  const ChatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    final prefs = ref.watch(preferencesProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    return SectionPage(
      title: l10n.tabChats,
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.enterSends),
          value: prefs.enterSends,
          onChanged: (on) => set(prefs.copyWith(enterSends: on)),
        ),
        if (!demo) ...[
          if (!kIsWeb)
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 26),
              title: Text(l10n.mediaVisibility),
              subtitle: Text(l10n.mediaVisibilityHint),
              value: prefs.saveMedia,
              onChanged: (on) => set(prefs.copyWith(saveMedia: on)),
            ),
          SettingsRow(
            icon: Icons.history,
            label: l10n.chatHistory,
            onTap: () => _open(context, const HistoryScreen()),
          ),
        ],
        if (!demo)
          SettingsRow(
            icon: Icons.star_outline,
            label: l10n.favorites,
            onTap: () => _go(context, Routes.favorites),
          ),
        if (demo) ...[
          const SettingsRow(
            icon: Icons.emoji_emotions_outlined,
            label: 'Autocollants et emojis',
          ),
          SettingsRow(
            icon: Icons.campaign,
            label: 'Listes de diffusion',
            onTap: () => openPreview(context, const BroadcastPreview()),
          ),
          const DemoSwitch(
            'Afficher le contenu 18+',
            hint: 'Réservé aux adultes. Désactivé par le contrôle parental.',
            initial: false,
          ),
        ],
      ],
    );
  }
}

class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    final modes = {
      ThemeMode.system: l10n.modeSystem,
      ThemeMode.light: l10n.modeLight,
      ThemeMode.dark: l10n.modeDark,
    };
    Widget dots(List<Color> colors, int chosen, ValueChanged<int> choose) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < colors.length; i++)
                IconButton(
                  tooltip: '${i + 1}',
                  onPressed: () => choose(i),
                  icon: CircleAvatar(
                    radius: 15,
                    backgroundColor: colors[i],
                    child: i == chosen
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                ),
            ],
          ),
        );
    final primary = Theme.of(context).colorScheme.primary;
    final ink = Theme.of(context).colorScheme.onSurface;
    return SectionPage(
      title: l10n.appearance,
      children: [
        SectionTitle(l10n.wallpaperTitle),
        const WallpaperPicker(),
        SectionTitle(l10n.chatTheme),
        dots(
          [for (final color in chatThemes) color ?? primary],
          prefs.chatTheme,
          (i) => set(prefs.copyWith(chatTheme: i)),
        ),
        if (canChangeIcon) ...[
          SectionTitle(l10n.appIcon),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final (id, icon, colour) in appIcons)
                  Semantics(
                    button: true,
                    selected: prefs.appIcon == id,
                    child: InkWell(
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final done = await setAppIcon(id);
                        if (done) set(prefs.copyWith(appIcon: id));
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              done ? l10n.appIconChanged : l10n.appIconFailed,
                            ),
                          ),
                        );
                      },
                      child: SizedBox(
                        width: 78,
                        child: Column(
                          spacing: 4,
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: colour,
                              child: Icon(
                                prefs.appIcon == id ? Icons.check : icon,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              appIconName(l10n, id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
            child: Text(l10n.appIconHint),
          ),
        ],
        SectionTitle(l10n.appColor),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (index, colour) in accents.indexed)
                Semantics(
                  button: true,
                  selected: prefs.accent == index,
                  label: '${l10n.appColor} ${index + 1}',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => set(prefs.copyWith(accent: index)),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: colour.main,
                      child: prefs.accent == index
                          ? const Icon(Icons.check, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SectionTitle(l10n.bubbles),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Wrap(
            spacing: 18,
            runSpacing: 20,
            children: [
              for (var index = 0; index < bubbleStyles; index++)
                Semantics(
                  button: true,
                  selected: prefs.bubbleStyle == index,
                  label: '${l10n.bubbles} ${index + 1}',
                  child: InkWell(
                    onTap: () => set(prefs.copyWith(bubbleStyle: index)),
                    child: Container(
                      width: 92,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: bubbleDecoration(
                        index,
                        mine: true,
                        fill: accent.main,
                        edge: Theme.of(context).colorScheme.outline,
                      ),
                      child: Icon(
                        prefs.bubbleStyle == index
                            ? Icons.check
                            : Icons.more_horiz,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SectionTitle(l10n.nightMode),
        RadioGroup<ThemeMode>(
          groupValue: prefs.themeMode,
          onChanged: (mode) => set(prefs.copyWith(themeMode: mode)),
          child: Column(
            children: [
              for (final entry in modes.entries)
                RadioListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                  value: entry.key,
                  title: Text(entry.value),
                ),
            ],
          ),
        ),
        SectionTitle(l10n.messageSize),
        _SizeSlider(prefs: prefs, set: set),
        SectionTitle(l10n.messageColor),
        dots(
          [for (final color in messageColors) color ?? ink],
          prefs.messageColor,
          (i) => set(prefs.copyWith(messageColor: i)),
        ),
      ],
    );
  }
}

class LanguageSection extends ConsumerWidget {
  const LanguageSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final chosen = ref.watch(languageProvider)?.languageCode ?? '';
    return SectionPage(
      title: l10n.language,
      children: [
        RadioGroup<String>(
          groupValue: chosen,
          onChanged: (code) => ref
              .read(languageProvider.notifier)
              .choose(code == null || code.isEmpty ? null : code),
          child: Column(
            children: [
              for (final entry in {
                '': l10n.systemLanguage,
                ...languages,
              }.entries)
                RadioListTile<String>(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                  value: entry.key,
                  title: Text(entry.value),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SizeSlider extends StatelessWidget {
  const _SizeSlider({required this.prefs, required this.set});

  final Preferences prefs;
  final ValueChanged<Preferences> set;

  @override
  Widget build(BuildContext context) {
    final at = messageScales.indexOf(prefs.messageScale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slider(
          max: messageScales.length - 1,
          divisions: messageScales.length - 1,
          value: (at < 0 ? 1 : at).toDouble(),
          label: '${(prefs.messageScale * 100).round()} %',
          onChanged: (value) =>
              set(prefs.copyWith(messageScale: messageScales[value.round()])),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Text(
            AppLocalizations.of(context).messageSample,
            style: TextStyle(fontSize: 15 * prefs.messageScale),
          ),
        ),
      ],
    );
  }
}

class PrivacySection extends ConsumerWidget {
  const PrivacySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    return SectionPage(
      title: l10n.privacySecurity,
      children: [
        // Who sees the photo, the bio, the presence; who may add to groups;
        // blocked accounts.
        SettingsRow(
          icon: Icons.visibility_outlined,
          label: l10n.menuPrivacy,
          value: l10n.privacyHint,
          onTap: () => _go(context, Routes.privacy),
        ),
        if (!demo) ...[
          SettingsRow(
            icon: Icons.password,
            label: l10n.appLock,
            onTap: () => manageLock(context, ref),
          ),
        ],
        SettingsRow(
          icon: Icons.shield_outlined,
          label: l10n.menuSecurity,
          onTap: () => _go(context, Routes.security),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.disappearing),
          subtitle: Text(l10n.ephemeralHint),
          trailing: DropdownButton<int>(
            value: chatTimers.contains(ref.watch(preferencesProvider).ephemeral)
                ? ref.watch(preferencesProvider).ephemeral
                : 0,
            underline: const SizedBox(),
            items: [
              for (final seconds in chatTimers)
                DropdownMenuItem(
                  value: seconds,
                  child: Text(timerLabel(l10n, seconds)),
                ),
            ],
            onChanged: (seconds) => ref
                .read(preferencesProvider.notifier)
                .change(
                  ref.read(preferencesProvider).copyWith(ephemeral: seconds),
                ),
          ),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.linkPreviews),
          subtitle: Text(l10n.linkPreviewsHint),
          value: ref.watch(preferencesProvider).linkPreviews,
          onChanged: (on) => ref
              .read(preferencesProvider.notifier)
              .change(ref.read(preferencesProvider).copyWith(linkPreviews: on)),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.captureChats),
          subtitle: Text(l10n.captureHint),
          value: ref.watch(preferencesProvider).chatCapture,
          onChanged: (on) => ref
              .read(preferencesProvider.notifier)
              .change(ref.read(preferencesProvider).copyWith(chatCapture: on)),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.captureStatuses),
          value: ref.watch(preferencesProvider).statusCapture,
          onChanged: (on) => ref
              .read(preferencesProvider.notifier)
              .change(
                ref.read(preferencesProvider).copyWith(statusCapture: on),
              ),
        ),
        if (demo) ...[
          const SectionTitle('Captures d’écran'),
          const DemoSwitch('Autoriser dans mes discussions'),
          const DemoSwitch('Autoriser sur mon profil'),
          const DemoSwitch('Autoriser sur mes stories'),
          const Padding(
            padding: EdgeInsets.fromLTRB(26, 0, 26, 8),
            child: Text(
              'Le blocage ne sera possible que sur Android. Le web et iPhone '
              'ne l’empêchent pas, et on peut toujours photographier un écran.',
            ),
          ),
          const Divider(),
          const SettingsRow(
            icon: Icons.password,
            label: 'Code PIN de l’application',
            value: '4 chiffres, empreinte ou Face ID',
          ),
          const DemoChoice('Auto-suppression des messages', [
            'Désactivée',
            '24 heures',
            '7 jours',
            '90 jours',
          ]),
          const DemoChoice('Numéro de téléphone (facultatif)', [
            'Non renseigné',
          ]),
          const DemoChoice('Qui peut m’appeler', [
            'Mes contacts',
            'Tout le monde',
            'Personne',
          ]),
          const DemoChoice('Supprimer mon compte s’il est inactif', [
            'Après 18 mois',
            'Après 12 mois',
            'Après 6 mois',
          ]),
          const DemoSwitch(
            'Synchroniser les contacts',
            hint: 'Rien n’est envoyé sans votre accord.',
            initial: false,
          ),
          const DemoSwitch(
            'Aperçu des liens',
            hint: 'Créé sur votre appareil, jamais par nos serveurs.',
          ),
        ],
      ],
    );
  }
}

/// Creates, changes or removes the code that closes the app.
Future<void> manageLock(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  if (!ref.read(lockProvider).hasPin) {
    await choosePin(context, ref);
    return;
  }
  if (!await askPin(context, ref) || !context.mounted) return;
  final canScan = await ref.read(biometricsProvider).available();
  if (!context.mounted) return;
  final change = await showDialog<bool>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l10n.appLock),
      children: [
        if (canScan)
          SwitchListTile(
            title: Text(l10n.biometric),
            value: ref.read(lockProvider).biometric,
            onChanged: (on) async {
              await ref.read(lockProvider.notifier).setBiometric(on);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ListTile(
          title: Text(l10n.changePin),
          onTap: () => Navigator.pop(context, true),
        ),
        ListTile(
          title: Text(l10n.removeLock),
          onTap: () => Navigator.pop(context, false),
        ),
      ],
    ),
  );
  if (change == null || !context.mounted) return;
  change
      ? await choosePin(context, ref)
      : await ref.read(lockProvider.notifier).remove();
}

class NotificationsSection extends StatelessWidget {
  const NotificationsSection({super.key});

  @override
  Widget build(BuildContext context) => SectionPage(
    title: 'Notifications',
    children: [
      for (final kind in const [
        'Discussions privées',
        'Groupes',
        'Statuts',
        'Directs',
      ]) ...[
        SectionTitle(kind),
        const DemoSwitch('Afficher les notifications'),
        const DemoSwitch('Aperçu du message'),
        const DemoChoice('Son', ['GudVib', 'Carillon', 'Bulle', 'Silencieux']),
        const DemoChoice('Vibration', [
          'Normale',
          'Courte',
          'Longue',
          'Aucune',
        ]),
        const DemoChoice('Priorité', ['Élevée', 'Normale', 'Discrète']),
        const DemoChoice('Exceptions', ['Aucune']),
      ],
      const SectionTitle('Appels'),
      const DemoChoice('Sonnerie', ['GudVib', 'Classique', 'Silencieux']),
      const DemoSwitch('Vibrer'),
      const SectionTitle('Dans l’application'),
      const DemoSwitch('Sons'),
      const DemoSwitch('Vibrations'),
      const DemoSwitch('Bannière en haut de l’écran'),
      const SectionTitle('Compteur sur l’icône'),
      const DemoSwitch('Afficher le compteur'),
      const DemoSwitch('Compter les discussions en sourdine', initial: false),
      const SectionTitle('Ne pas déranger'),
      const DemoSwitch('Plages horaires silencieuses', initial: false),
      const DemoChoice('Horaires', ['22:00 – 07:00', '23:00 – 06:00']),
      const DemoSwitch('Réactions à mes messages'),
      const SettingsRow(
        icon: Icons.restore,
        label: 'Réinitialiser toutes les notifications',
      ),
    ],
  );
}

class DataSection extends ConsumerWidget {
  const DataSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    return SectionPage(
      title: l10n.dataStorage,
      children: [
        if (!demo) ...[
          SettingsRow(
            icon: Icons.sd_storage,
            label: l10n.menuStorage,
            onTap: () => _go(context, Routes.storage),
          ),
          const _KeepVoices(),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 8, 26, 8),
            child: Text(l10n.mediaLater),
          ),
        ],
        if (demo) ...[
          const SettingsRow(
            icon: Icons.sd_storage,
            label: 'Gérer le stockage',
            value: '1,4 Go utilisés',
          ),
          SettingsRow(
            icon: Icons.perm_media,
            label: 'Médias partagés',
            onTap: () => openPreview(context, const SharedMediaPreview()),
          ),
          const SettingsRow(
            icon: Icons.network_check,
            label: 'Utilisation du réseau',
            value: '210 Mo envoyés · 860 Mo reçus',
          ),
          const DemoSwitch('Moins de données pour les appels', initial: false),
          const SectionTitle('Téléchargement automatique'),
          const DemoChoice('Avec les données mobiles', [
            'Photos',
            'Aucun média',
            'Tous les médias',
          ]),
          const DemoChoice('En Wi-Fi', ['Tous les médias', 'Photos', 'Aucun']),
          const DemoChoice('En itinérance', ['Aucun média', 'Photos']),
          const DemoChoice('Qualité d’envoi des photos et vidéos', [
            'Haute qualité',
            'Économie de données',
          ]),
          const DemoChoice('Proxy', ['Désactivé']),
          SettingsRow(
            icon: Icons.cloud_upload_outlined,
            label: l10n.backupTitle,
            onTap: () => _go(context, Routes.backup),
          ),
        ],
      ],
    );
  }
}

/// How long this device keeps the sound of voice notes.
class _KeepVoices extends ConsumerWidget {
  const _KeepVoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final choices = {
      0: l10n.keepAlways,
      30: l10n.keepDays(30),
      90: l10n.keepDays(90),
      365: l10n.keepDays(365),
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 26),
      horizontalTitleGap: 22,
      leading: const Icon(Icons.mic_none, size: 25),
      title: Text(
        l10n.keepVoices,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(choices[prefs.keepVoiceDays] ?? l10n.keepAlways),
      onTap: () async {
        final days = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(l10n.keepVoices),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(l10n.keepVoicesHint),
              ),
              for (final MapEntry(:key, :value) in choices.entries)
                ListTile(
                  title: Text(value),
                  trailing: key == prefs.keepVoiceDays
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(context, key),
                ),
            ],
          ),
        );
        if (days == null) return;
        await ref
            .read(preferencesProvider.notifier)
            .change(
              ref.read(preferencesProvider).copyWith(keepVoiceDays: days),
            );
      },
    );
  }
}

class ParentalSection extends StatelessWidget {
  const ParentalSection({super.key});

  @override
  Widget build(BuildContext context) => const SectionPage(
    title: 'Contrôle parental',
    children: [
      DemoSwitch('Activer le contrôle parental', initial: false),
      SettingsRow(icon: Icons.password, label: 'Code du parent'),
      DemoSwitch('Bloquer le contenu 18+'),
      DemoChoice('Qui peut écrire', ['Contacts seulement', 'Tout le monde']),
      DemoSwitch('Bloquer les directs', initial: false),
      DemoSwitch('Bloquer les achats Premium'),
      DemoChoice('Temps d’écran par jour', [
        'Sans limite',
        '1 heure',
        '2 heures',
      ]),
    ],
  );
}

class AccessibilitySection extends ConsumerWidget {
  const AccessibilitySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    return SectionPage(
      title: l10n.accessibility,
      children: [
        SectionTitle(l10n.messageSize),
        _SizeSlider(prefs: prefs, set: set),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.boldText),
          value: prefs.boldText,
          onChanged: (on) => set(prefs.copyWith(boldText: on)),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 26),
          title: Text(l10n.reduceMotion),
          value: prefs.reduceMotion,
          onChanged: (on) => set(prefs.copyWith(reduceMotion: on)),
        ),
      ],
    );
  }
}
