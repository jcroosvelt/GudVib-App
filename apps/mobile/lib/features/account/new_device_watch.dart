import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../demo/demo_mode.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import '../auth/data/session_store.dart';
import 'account_repository.dart';

/// Which devices of the account this one already knows about.
final knownDevicesStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

/// Signed-in devices this one has not been told about yet. The first look only
/// takes note of those already there.
Future<List<Device>> unknownDevices(
  List<Device> devices,
  SessionStore store,
) async {
  final current = devices.where((d) => d.current).firstOrNull;
  if (current == null) return const [];
  final name = 'gudvib.devices.${current.id}';
  final raw = await store.read(name);
  if (raw == null) {
    await store.write(name, jsonEncode([for (final d in devices) d.id]));
    return const [];
  }
  final known = (jsonDecode(raw) as List).toSet();
  return [
    for (final device in devices)
      if (!device.current && !known.contains(device.id)) device,
  ];
}

Future<void> acknowledgeDevice(
  List<Device> devices,
  String id,
  SessionStore store,
) async {
  final current = devices.where((d) => d.current).firstOrNull;
  if (current == null) return;
  final name = 'gudvib.devices.${current.id}';
  final known = (jsonDecode(await store.read(name) ?? '[]') as List).toSet();
  await store.write(name, jsonEncode([...known, id]));
}

/// Looks for a new device while the app is open, and asks about it.
class NewDeviceWatch extends ConsumerStatefulWidget {
  const NewDeviceWatch({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NewDeviceWatch> createState() => _NewDeviceWatchState();
}

class _NewDeviceWatchState extends ConsumerState<NewDeviceWatch>
    with WidgetsBindingObserver {
  Timer? _timer;
  var _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => _look());
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  Future<void> _look() async {
    if (_asking || !mounted || ref.read(authProvider) is! SignedIn) return;
    // Only an account on a server has other devices (the demo has its own).
    if (!ref.read(demoModeProvider) &&
        ref.read(authRepositoryProvider) is! RemoteAuthRepository) {
      return;
    }
    _asking = true;
    try {
      final account = ref.read(accountRepositoryProvider);
      final store = ref.read(knownDevicesStoreProvider);
      final devices = await account.devices();
      for (final device in await unknownDevices(devices, store)) {
        if (!mounted) return;
        final mine = await _ask(device);
        if (mine == null) return;
        if (!mine) await account.revokeDevice(device.id);
        await acknowledgeDevice(devices, device.id, store);
      }
    } on AuthFailure {
      // Offline: the next look will tell.
    } finally {
      _asking = false;
    }
  }

  Future<bool?> _ask(Device device) {
    final l10n = AppLocalizations.of(context);
    final platform = switch (device.platform) {
      'android' => 'Android',
      'ios' => 'iPhone / iPad',
      _ => 'Web',
    };
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.phonelink_lock),
        title: Text(l10n.newDeviceTitle),
        content: Text(l10n.newDeviceText(platform)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.disconnect),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.newDeviceMine),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
