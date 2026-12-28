import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/large_text.dart';
import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import 'account_repository.dart';
import 'failure_message.dart';
import 'loaded_body.dart';

class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  final _body = GlobalKey<LoadedBodyState<List<Device>>>();

  AccountRepository get _repository => ref.read(accountRepositoryProvider);

  /// Signing a device out cannot be undone, so it is confirmed first.
  Future<void> _revoke(String question, Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.disconnect),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await action();
      await _body.currentState?.load();
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String platform(String value) => switch (value) {
      'android' => 'Android',
      'ios' => 'iPhone / iPad',
      _ => 'Web',
    };
    Widget disconnect(Device device) => TextButton(
      onPressed: () => _revoke(
        l10n.disconnectQuestion,
        () => _repository.revokeDevice(device.id),
      ),
      child: Text(l10n.disconnect),
    );
    return BrandScaffold(
      title: Text(l10n.menuDevices),
      body: LoadedBody<List<Device>>(
        key: _body,
        load: () => _repository.devices(),
        builder: (context, devices) => ListView(
          padding: const EdgeInsets.symmetric(vertical: Spacing.m),
          children: [
            ListTile(
              leading: const Icon(Icons.cloud_sync_outlined),
              title: Text(l10n.backupTitle),
              subtitle: Text(l10n.backupSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.backup),
            ),
            const Divider(),
            for (final device in devices) ...[
              ListTile(
                leading: Icon(
                  device.platform == 'web'
                      ? Icons.desktop_windows_outlined
                      : Icons.smartphone,
                ),
                title: Text(platform(device.platform)),
                subtitle: Text(
                  device.current
                      ? l10n.thisDevice
                      : l10n.lastActive(device.lastActiveOn ?? '—'),
                ),
                trailing: device.current || largeText(context)
                    ? null
                    : disconnect(device),
              ),
              if (!device.current && largeText(context))
                Align(
                  alignment: Alignment.centerRight,
                  child: disconnect(device),
                ),
            ],
            if (devices.any((d) => !d.current))
              Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: OutlinedButton.icon(
                  onPressed: () => _revoke(
                    l10n.disconnectOthersQuestion,
                    _repository.revokeOtherDevices,
                  ),
                  icon: const Icon(Icons.logout),
                  label: Text(l10n.disconnectOthers),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
