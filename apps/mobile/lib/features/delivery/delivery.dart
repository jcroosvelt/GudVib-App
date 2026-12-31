// What is still to send leaves even when the application is closed, and what
// is sent to this phone arrives: the system wakes it when there is a network
// (WorkManager) or when the server says something came (Firebase).
import 'dart:convert';
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/network/net_client.dart';
import '../account/account_repository.dart';
import '../channels/channels_repository.dart';
import '../notifications/data/notice_queue.dart';
import '../notifications/data/phone_notices.dart';
import '../notifications/notices.dart';
import '../premium/premium.dart';
import '../scheduled/scheduled.dart';
import '../scheduled/scheduled_files.dart';
import '../chats/data/messaging.dart';
import '../auth/auth_controller.dart';
import '../auth/data/account_slots.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import '../auth/data/session_store.dart';
import '../calls/data/calls_repository.dart';
import '../chats/data/messaging_setup.dart';
import '../keys/device_keys.dart';
import '../settings/preferences.dart';
import 'gate_web.dart' if (dart.library.io) 'gate_io.dart';

const _work = 'gudvib.delivery';
const _alive = 'gudvib.alive';

/// A call kept for the application is only worth ringing this long.
const _ringsFor = Duration(minutes: 5);

bool get _onPhone => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Asks the system to run a delivery as soon as there is a network, and again
/// until everything has left. It survives the application and a restart of the
/// phone.
Future<void> scheduleDelivery() async {
  if (!_onPhone) return;
  try {
    await Workmanager().registerOneOffTask(
      _work,
      _work,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
      backoffPolicy: BackoffPolicy.linear,
      backoffPolicyDelay: const Duration(seconds: 30),
    );
  } catch (_) {
    // Without it the messages leave the next time the application is opened.
  }
}

/// Asks the system to wake the application when something written in advance
/// is to leave. It waits for a network if there is none.
Future<void> wakeAt(DateTime at, String id) async {
  if (!_onPhone) return;
  final wait = at.difference(DateTime.now());
  try {
    final name = 'gudvib.send.$id.${at.millisecondsSinceEpoch}';
    await Workmanager().registerOneOffTask(
      name,
      _work,
      initialDelay: wait.isNegative ? Duration.zero : wait,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  } catch (_) {
    // It then leaves the next time the application is opened.
  }
}

final wakeProvider = Provider<Future<void> Function(DateTime, String)>(
  (ref) => wakeAt,
);

final deliveryProvider = Provider<Future<void> Function()>(
  (ref) => scheduleDelivery,
);

/// Called once when the application starts, before it reads anything.
Future<void> startDelivery() async {
  await claimForApp();
  if (!_onPhone) return;
  try {
    await Workmanager().initialize(deliveryDispatcher);
    // Twice a day, even if the application is never opened: the session stays
    // alive, so that the server keeps sending notifications to this phone.
    await Workmanager().registerPeriodicTask(
      _alive,
      _alive,
      frequency: const Duration(hours: 12),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (_) {
    // As above.
  }
}

@pragma('vm:entry-point')
void deliveryDispatcher() {
  Workmanager().executeTask((task, input) => deliverWhileClosed());
}

/// A notification arrived while the application was closed or out of sight.
/// The server says only what kind of thing and where: the phone writes it.
@pragma('vm:entry-point')
Future<void> deliverOnPush(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  const store = SecureSessionStore();
  final data = <String, Object?>{...message.data};
  final writes = data['kind'] != null && data['body'] != null;
  if (writes) await keepNotices(store, [data]);
  if (await deliverWhileClosed()) return;
  // Not read yet (no network): say at least what the server said.
  if (writes && data['kind'] != 'missed') {
    await showNotice(plainNotice(data), await _language(store));
  }
  await scheduleDelivery();
}

/// A button of a notification, touched while the application is out of sight.
@pragma('vm:entry-point')
Future<void> onNoticeAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final target = noticeTarget(response.payload);
  final act = response.actionId;
  if (target == null || act == null || target.chat == null) return;
  await keepNotices(const SecureSessionStore(), [
    {
      'act': act,
      'slot': target.slot,
      'chat': target.chat,
      'call': ?target.call,
      'text': ?response.input,
    },
  ]);
  if (await deliverWhileClosed()) return;
  await scheduleDelivery();
}

Future<Locale> _language(SessionStore store) async {
  final chosen = await store.read('gudvib.language');
  return chosen == null ? PlatformDispatcher.instance.locale : Locale(chosen);
}

/// False if something remains, so that it is tried again.
Future<bool> deliverWhileClosed() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    return await runAsJob(_deliverAll);
  } catch (_) {
    // Nothing is logged: it may concern keys or messages.
    return false;
  }
}

Future<bool> _deliverAll(bool Function() mustStop) async {
  const store = SecureSessionStore();
  final preferences = await savedPreferences(store) ?? const Preferences();
  proxyAddress = preferences.proxy;
  final slots = [for (final a in await deviceAccounts(store)) a.slot];
  if (slots.isEmpty) slots.add(await activeSlot(store));
  var done = true;
  for (final slot in slots) {
    if (mustStop()) return false;
    final container = ProviderContainer(
      overrides: [
        accountStoreProvider.overrideWithValue(_OfAccount(store, slot)),
      ],
    );
    try {
      if (!await _deliver(container, preferences, mustStop, slot)) {
        done = false;
      }
    } on AuthFailure catch (error) {
      if (error.unreachable) done = false;
    } on DeviceKeysLost {
      // Only the open application can repair this.
    } finally {
      container.dispose();
    }
  }
  if (done) await showLeftNotices(store, await _language(store));
  return done;
}

Future<bool> _deliver(
  ProviderContainer container,
  Preferences preferences,
  bool Function() mustStop,
  int slot,
) async {
  final session = container.read(authRepositoryProvider);
  if (session is! RemoteAuthRepository || !session.isConfigured) return true;
  if (!await session.hasSession) return true;
  final keys = await container.read(deviceKeysProvider.future);
  final mls = await keys?.local();
  if (keys == null || mls == null) return true;
  final messaging = messagingFor(
    keys: keys,
    mls: mls,
    preferences: () => preferences,
    sendsReadReceipts: () async {
      try {
        final privacy = await container
            .read(accountRepositoryProvider)
            .privacy();
        return privacy.enabled('readReceipts');
      } on Exception {
        return false;
      }
    },
  )..mustStop = mustStop;
  await messaging.sync();
  await keepRinging(messaging.store, mls.identity, messaging.takeRinging());
  const store = SecureSessionStore();
  await settleNotices(
    NoticeAccount(
      slot: slot,
      messaging: messaging,
      account: container.read(accountRepositoryProvider),
      channels: container.read(channelsRepositoryProvider),
      calls: container.read(callsRepositoryProvider),
    ),
    store,
    preferences,
    await _language(store),
  );
  final sent =
      await ScheduledStore(
        container.read(accountStoreProvider),
        container.read(scheduledFilesProvider),
        messaging.userId,
      ).run(
        DateTime.now(),
        premium: await _premium(container),
        send: (item, bytes) => sendScheduled(
          item,
          bytes,
          messaging: messaging,
          channels: container.read(channelsRepositoryProvider),
          preferences: preferences,
        ),
      );
  for (final item in sent.waiting) {
    if (!item.failed && item.at.isAfter(DateTime.now())) {
      await wakeAt(item.at, item.id);
    }
  }
  await messaging.flush();
  return sent.done && !await messaging.hasWaiting();
}

/// Unknown counts as yes: a repeating send is not stopped by a bad network.
Future<bool> _premium(ProviderContainer container) async {
  try {
    final state = await container.read(premiumRepositoryProvider)?.state();
    return state?.active ?? true;
  } on Exception {
    return true;
  }
}

String _ringingKey(String identity) => 'gudvib.ringing.$identity';

/// Calls found while closed, for the application to ring when it opens.
Future<void> keepRinging(
  SessionStore store,
  String identity,
  List<IncomingCall> calls,
) async {
  if (calls.isEmpty) return;
  await store.write(
    _ringingKey(identity),
    jsonEncode({
      'at': DateTime.now().toIso8601String(),
      'calls': [
        for (final c in calls)
          {'chat': c.chatId, 'id': c.id, 'key': c.key, 'video': c.video},
      ],
    }),
  );
}

/// The calls kept above, once; none if they are too old.
Future<List<IncomingCall>> takeKeptRinging(
  SessionStore store,
  String identity,
) async {
  final raw = await store.read(_ringingKey(identity));
  if (raw == null) return const [];
  await store.delete(_ringingKey(identity));
  final saved = jsonDecode(raw) as Map<String, Object?>;
  final at = DateTime.parse(saved['at']! as String);
  if (DateTime.now().difference(at) > _ringsFor) return const [];
  return [
    for (final item in saved['calls']! as List)
      if (item case {
        'chat': final String chat,
        'id': final String id,
        'key': final String key,
        'video': final bool video,
      })
        (chatId: chat, id: id, key: key, video: video),
  ];
}

/// The accounts of this phone, seen as if [slot] were the one in use. The
/// choice the person made is not touched.
class _OfAccount implements SessionStore {
  const _OfAccount(this.inner, this.slot);

  final SessionStore inner;
  final int slot;

  @override
  Future<String?> read(String key) async =>
      key == activeSlotKey ? '$slot' : inner.read(key);

  @override
  Future<void> write(String key, String value) => inner.write(key, value);

  @override
  Future<void> delete(String key) => inner.delete(key);
}
