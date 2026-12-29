import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/network/net_client.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/session_store.dart';
import '../preferences.dart';
import 'settings_widgets.dart';

const _usageKey = 'gudvib.usage';

String readableSize(int bytes) => bytes < 1024
    ? '$bytes o'
    : bytes < 1024 * 1024
    ? '${(bytes / 1024).toStringAsFixed(1)} Ko'
    : '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo';

/// Adds what was counted since the last time to what is kept on the device.
Future<(int, int)> keepUsage({
  bool reset = false,
  SessionStore store = const SecureSessionStore(),
}) async {
  var sent = 0;
  var received = 0;
  try {
    final raw = reset ? null : await store.read(_usageKey);
    if (raw != null) {
      final kept = jsonDecode(raw) as List;
      sent = kept[0] as int;
      received = kept[1] as int;
    }
    if (!reset) {
      sent += bytesSent;
      received += bytesReceived;
    }
    bytesSent = 0;
    bytesReceived = 0;
    await store.write(_usageKey, jsonEncode([sent, received]));
  } on Exception {
    // Nowhere to keep it: what is in memory is all there is.
    sent = bytesSent;
    received = bytesReceived;
  }
  return (sent, received);
}

class NetworkUsageScreen extends StatefulWidget {
  const NetworkUsageScreen({super.key});

  @override
  State<NetworkUsageScreen> createState() => _NetworkUsageScreenState();
}

class _NetworkUsageScreenState extends State<NetworkUsageScreen> {
  late var _usage = keepUsage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SectionPage(
      title: l10n.networkUsage,
      children: [
        FutureBuilder(
          future: _usage,
          builder: (context, snapshot) {
            final (sent, received) = snapshot.data ?? (0, 0);
            return Column(
              children: [
                for (final (icon, label, bytes) in [
                  (Icons.upload, l10n.bytesSent, sent),
                  (Icons.download, l10n.bytesReceived, received),
                  (Icons.swap_vert, l10n.bytesTotal, sent + received),
                ])
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                    leading: Icon(icon),
                    title: Text(label),
                    trailing: Text(readableSize(bytes)),
                  ),
              ],
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
          child: Text(l10n.networkUsageHint),
        ),
        Center(
          child: TextButton(
            onPressed: () => setState(() => _usage = keepUsage(reset: true)),
            child: Text(l10n.reset),
          ),
        ),
      ],
    );
  }
}

class ProxyScreen extends ConsumerStatefulWidget {
  const ProxyScreen({super.key});

  @override
  ConsumerState<ProxyScreen> createState() => _ProxyScreenState();
}

class _ProxyScreenState extends ConsumerState<ProxyScreen> {
  late final _address = TextEditingController(
    text: ref.read(preferencesProvider).proxy,
  );
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _save(String value) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final address = value.trim();
    if (address.isNotEmpty && !isProxyAddress(address)) {
      setState(() => _error = l10n.proxyInvalid);
      return;
    }
    setState(() => _error = null);
    final prefs = ref.read(preferencesProvider);
    await ref
        .read(preferencesProvider.notifier)
        .change(prefs.copyWith(proxy: address));
    messenger.showSnackBar(
      SnackBar(content: Text(address.isEmpty ? l10n.proxyOff : l10n.proxyOn)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SectionPage(
      title: l10n.proxy,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.m,
            children: [
              Text(l10n.proxyHint),
              TextField(
                controller: _address,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.proxyAddress,
                  hintText: '192.168.1.10:8080',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
              FilledButton(
                onPressed: () => _save(_address.text),
                child: Text(l10n.save),
              ),
              TextButton(
                onPressed: () {
                  _address.clear();
                  _save('');
                },
                child: Text(l10n.proxyRemove),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

bool isProxyAddress(String value) {
  final match = RegExp(r'^[A-Za-z0-9.-]{1,253}:(\d{1,5})$').firstMatch(value);
  final port = int.tryParse(match?[1] ?? '') ?? 0;
  return port > 0 && port < 65536;
}
