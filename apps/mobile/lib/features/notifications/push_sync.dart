import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../calls/data/calls_repository.dart';
import '../delivery/delivery.dart';
import '../channels/channels_repository.dart';
import '../emoji/emoji_font.dart';
import 'data/phone_notices.dart';
import 'notices.dart';
import '../media/presentation/pick_media.dart';
import '../../app/router.dart';
import '../../core/network/api_client.dart';
import '../auth/auth_controller.dart';
import '../calls/data/call_tone.dart';
import '../channels/channels_screens.dart';
import '../auth/data/remote_auth_repository.dart';
import '../chats/chats_controller.dart';
import '../contacts/requests.dart';
import '../settings/preferences.dart';
import '../../l10n/app_localizations.dart';
import '../update/app_update.dart';
import 'data/battery.dart';
import 'data/push.dart';

const _askedKey = 'gudvib.battery.asked';

/// Icons that hide what the application is: a notification would say it.
const _discreet = {'Notes', 'Calc', 'Weather'};

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// What the server must know to notify this phone, or null if it must not.
Map<String, Object?>? pushRegistration(
  Preferences prefs,
  String token,
  String language,
) {
  if (_discreet.contains(prefs.appIcon)) return null;
  if (![
    prefs.notifyChats,
    prefs.notifyGroups,
    prefs.notifyChannels,
    prefs.notifyStatuses,
    prefs.notifyReactions,
    prefs.notifyRequests,
    prefs.notifyJoined,
    prefs.notifyPinned,
  ].contains(true)) {
    return null;
  }
  return {
    'token': token,
    // This application writes its notifications itself.
    'rich': true,
    'language': const {'fr', 'en', 'es', 'pt'}.contains(language)
        ? language
        : 'fr',
    'direct': prefs.notifyChats,
    'groups': prefs.notifyGroups,
    'channels': prefs.notifyChannels,
    'statuses': prefs.notifyStatuses,
    'reactions': prefs.notifyReactions,
    'requests': prefs.notifyRequests,
    'joined': prefs.notifyJoined,
    'pinned': prefs.notifyPinned,
    'mutedStatuses': prefs.statusMuted.where(_uuid.hasMatch).toList(),
    'muted': prefs.mutedChats.where(_uuid.hasMatch).take(1000).toList(),
  };
}

/// Keeps the server told of this phone, and opens what a notification is about.
class PushSync extends ConsumerStatefulWidget {
  const PushSync({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<PushSync> createState() => _PushSyncState();
}

class _PushSyncState extends ConsumerState<PushSync> {
  StreamSubscription<String>? _renewed;
  StreamSubscription<String>? _opened;
  StreamSubscription<Map<String, Object?>>? _arrived;

  /// What the server was last told, and for which session.
  Object? _session;
  String? _told;
  var _busy = false;
  var _again = false;
  var _listening = false;

  /// Coming back to the application: someone may have asked meanwhile.
  late final _resumed = AppLifecycleListener(
    onResume: () => ref.invalidate(requestsProvider),
  );

  @override
  void initState() {
    super.initState();
    _resumed;
    _backToCapture();
    _useSounds();
    // The present-day emojis, on Wi-Fi, once.
    ref.read(emojiFontProvider);
  }

  void _useSounds() {
    final prefs = ref.read(preferencesProvider);
    useNotificationSounds(
      direct: prefs.toneChats,
      groups: prefs.toneGroups,
      ringtone: prefs.ringtone,
      own: prefs.ownSounds,
    ).ignore();
  }

  /// Android closed the application while the camera was open: go back to the
  /// conversation, which takes the photo.
  Future<void> _backToCapture() async {
    try {
      final chatId = await ref
          .read(accountStoreProvider)
          .read(pendingCaptureKey);
      if (chatId != null && _uuid.hasMatch(chatId) && mounted) {
        widget.router.push(Routes.chat(chatId));
      }
    } on Exception {
      // No store, as in a test.
    }
  }

  @override
  void dispose() {
    _resumed.dispose();
    _renewed?.cancel();
    _opened?.cancel();
    _arrived?.cancel();
    super.dispose();
  }

  void _open(String about) {
    if (about == pushJoined) {
      widget.router.push(Routes.contacts);
    } else if (about.startsWith('$pushChannel:')) {
      final id = about.substring(pushChannel.length + 1);
      if (_uuid.hasMatch(id)) {
        widget.router.routerDelegate.navigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => ChannelScreen(id)),
        );
      }
    } else if (about == pushLive) {
      widget.router.go(Routes.stories);
    } else if (about == pushRequest) {
      ref.invalidate(requestsProvider);
      widget.router.go(Routes.chats);
    } else if (about.startsWith('$pushOfficial:')) {
      final id = about.substring(pushOfficial.length + 1);
      if (_uuid.hasMatch(id)) widget.router.push(Routes.official(id));
    } else if (_uuid.hasMatch(about)) {
      widget.router.push(Routes.chat(about));
    }
  }

  /// The notifications written by the phone: a touch opens what it is about.
  Future<void> _written() async {
    try {
      await phoneNotices.initialize(
        settings: noticeSettings,
        onDidReceiveNotificationResponse: _touched,
        onDidReceiveBackgroundNotificationResponse: onNoticeAction,
      );
      final launch = await phoneNotices.getNotificationAppLaunchDetails();
      if (mounted && (launch?.didNotificationLaunchApp ?? false)) {
        _touched(launch!.notificationResponse!);
      }
    } catch (_) {
      // No notifications here, as in a test.
    }
  }

  void _touched(NotificationResponse response) {
    final target = noticeTarget(response.payload);
    if (target == null || !mounted) return;
    if (response.actionId == actionAnswer) answerAtOnce = target.call;
    // A ringing call opens its own screen.
    if (target.call == null) _open(target.about);
  }

  /// Announced while the application is on screen: Android shows nothing of
  /// it by itself. Messages come in at once and are then said with their
  /// words; a call already rings, a live has its banner.
  Future<void> _heard(Map<String, Object?> data) async {
    final kind = data['kind'];
    final about = data['chat'] as String? ?? '';
    if (kind == null || data['body'] == null) return;
    if (kind == 'message' || kind == 'call' || kind == 'missed') {
      unawaited(ref.read(chatsProvider.notifier).refresh());
      return;
    }
    if (kind == 'live' || about == ChannelScreen.onScreen) return;
    if (kind == 'request') ref.invalidate(requestsProvider);
    var notice = plainNotice(data);
    try {
      final place = (await ref.read(channelsRepositoryProvider)?.mine())
          ?.where((c) => c.id == about)
          .firstOrNull;
      if (place != null) {
        final preview =
            ref.read(preferencesProvider).notifyPreview &&
            (kind == 'channel' || kind == 'official');
        notice = Notice(
          id: notice.id,
          title: place.name,
          body: preview ? place.lastText ?? notice.body : notice.body,
          channel: notice.channel,
          target: notice.target,
        );
      }
    } on Exception {
      // Said in the server's words.
    }
    if (!mounted) return;
    try {
      await showNotice(
        notice,
        Localizations.maybeLocaleOf(context) ?? const Locale('fr'),
      );
    } catch (_) {
      // No notifications here, as in a test.
    }
  }

  Future<void> _listen(PushPhone phone) async {
    _listening = true;
    unawaited(_written());
    _renewed = phone.renewed.listen((_) => _sync());
    _opened = phone.opened.listen(_open);
    _arrived = phone.arrived.listen(_heard);
    final first = await phone.openedWith();
    if (first != null && mounted) _open(first);
  }

  Future<void> _sync() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        await _tell();
      } while (_again && mounted);
    } on Exception {
      // Offline or signed out: said again at the next change.
    } finally {
      _busy = false;
    }
  }

  Future<void> _tell() async {
    final session = ref.read(chatsProvider).messaging;
    final client = ref.read(apiClientProvider);
    final auth = ref.read(authRepositoryProvider);
    if (session == null || client == null || auth is! RemoteAuthRepository) {
      return;
    }
    final language = Localizations.localeOf(
      widget.router.routerDelegate.navigatorKey.currentContext ?? context,
    ).languageCode;
    final phone = await ref.read(pushPhoneProvider.future);
    if (phone == null || !mounted) return;
    if (!_listening) await _listen(phone);
    if (!identical(session, _session)) {
      _session = session;
      _told = null;
    }
    final allowed = await phone.allow();
    final address = allowed ? await phone.address() : null;
    if (!mounted) return;
    final wanted = address == null
        ? null
        : pushRegistration(ref.read(preferencesProvider), address, language);
    // The server reminds a phone left on an older version.
    if (wanted != null) {
      try {
        final build = await ref.read(installedBuildProvider.future);
        if (build > 0) wanted['build'] = build;
      } catch (_) {
        // Not known here: nothing is said.
      }
      if (!mounted) return;
    }
    final prefs = ref.read(preferencesProvider);
    final sounds = {
      'direct': prefs.toneChats,
      'groups': prefs.toneGroups,
      'ringtone': prefs.ringtone,
    };
    final only = !prefs.allAccounts && address != null;
    final told = jsonEncode([wanted, sounds, only]);
    if (told == _told) return;
    await auth.authorised(
      (access) => wanted == null
          ? client.deleteJson('me/device/push', token: access)
          : client.putJson('me/device/push', token: access, body: wanted),
    );
    if (only && wanted != null) {
      await auth.authorised(
        (access) => client.putJson(
          'me/device/push/only',
          token: access,
          body: {'token': address},
        ),
      );
    }
    _told = told;
    if (mounted) ref.read(pushActiveProvider.notifier).set(wanted != null);
    if (wanted != null) {
      unawaited(_askToStayAwake());
      // Which sounds its notifications ring with.
      try {
        await auth.authorised(
          (access) => client.putJson(
            'me/device/push/sounds',
            token: access,
            body: sounds,
          ),
        );
      } on Exception {
        // Said again at the next change; the notifications arrive anyway.
        _told = null;
      }
    }
  }

  /// Once: asks to keep the phone from putting the application to sleep, which
  /// can hold back what arrives while it is closed.
  Future<void> _askToStayAwake() async {
    final battery = ref.read(batterySavingProvider);
    final store = ref.read(accountStoreProvider);
    if (await battery.free() != false) return;
    if (await store.read(_askedKey) != null) return;
    await store.write(_askedKey, '1');
    final context = widget.router.routerDelegate.navigatorKey.currentContext;
    if (!mounted || context == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.backgroundReceive),
        content: Text(l10n.backgroundWhy),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.backgroundLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.backgroundAllow),
          ),
        ],
      ),
    );
    if (yes ?? false) await battery.ask();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(chatsProvider.select((s) => s.messaging), (_, _) => _sync());
    // All that the server is told of, so that each change reaches it.
    ref.listen(
      preferencesProvider.select(
        (p) =>
            (jsonEncode(pushRegistration(p, '', '')), p.appIcon, p.allAccounts),
      ),
      (_, _) => _sync(),
    );
    ref.listen(
      preferencesProvider.select(
        (p) => (p.toneChats, p.toneGroups, p.ringtone),
      ),
      (_, _) {
        _useSounds();
        _sync();
      },
    );
    return widget.child;
  }
}
