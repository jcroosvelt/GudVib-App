// What is still to send leaves even when the application is closed, and what
// is sent to this phone arrives: the system wakes it when there is a network
// (WorkManager) or when the server says something came (Firebase).
import 'dart:convert';
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gudvib_widget/gudvib_widget.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/network/net_client.dart';
import '../../l10n/app_localizations.dart';
import '../chats/data/chat_models.dart';
import '../home_widget/home_widget.dart';
import '../lock/app_lock.dart';
import '../settings/language.dart';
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
@pragma('vm:entry-point')
Future<void> deliverOnPush(RemoteMessage message) async {
  if (await deliverWhileClosed()) return;
  await scheduleDelivery();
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
      if (!await _deliver(container, preferences, mustStop)) done = false;
    } on AuthFailure catch (error) {
      if (error.unreachable) done = false;
    } on DeviceKeysLost {
      // Only the open application can repair this.
    } finally {
      container.dispose();
    }
  }
  return done;
}

Future<bool> _deliver(
  ProviderContainer container,
  Preferences preferences,
  bool Function() mustStop,
) async {
  final session = container.read(authRepositoryProvider);
  if (session is! RemoteAuthRepository || !session.isConfigured) return true;
  if (!await session.hasSession) {
    await _homeWidget(container, preferences, null);
    return true;
  }
  final keys = await container.read(deviceKeysProvider.future);
  final mls = await keys?.local();
  if (keys == null || mls == null) return true;
  final messaging = messagingFor(
    keys: keys,
    mls: mls,
    preferences: () => preferences,
    sendsReadReceipts: () async => false,
  )..mustStop = mustStop;
  await messaging.sync();
  await keepRinging(messaging.store, mls.identity, messaging.takeRinging());
  await messaging.flush();
  await _homeWidget(container, preferences, await messaging.conversations());
  return !await messaging.hasWaiting();
}

/// What came while the application was closed also shows on the home screen,
/// for the account in use.
Future<void> _homeWidget(
  ProviderContainer container,
  Preferences preferences,
  List<Conversation>? conversations,
) async {
  const store = SecureSessionStore();
  final account = container.read(accountStoreProvider);
  if (account is _OfAccount && account.slot != await activeSlot(store)) return;
  await showOnHomeScreen(
    homeWidgetContent(
      l10n: lookupAppLocalizations(await savedLanguage(store)),
      signedIn: conversations != null,
      hasCode: await hasAppCode(store),
      appIcon: preferences.appIcon,
      conversations: conversations ?? const [],
    ),
  );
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
