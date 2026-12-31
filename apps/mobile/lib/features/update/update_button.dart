// Under the team's message that announces a version: one button, from the
// download to the installation, without leaving the conversation.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'app_update.dart';
import 'update_installer.dart';

class UpdateButton extends ConsumerStatefulWidget {
  const UpdateButton(this.postId, {super.key});

  final String postId;

  @override
  ConsumerState<UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends ConsumerState<UpdateButton> {
  UpdateStep? _step;
  var _done = 0.0;

  void _say(String text) {
    if (!mounted) return;
    setState(() => _step = null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _update(AppRelease release) async {
    final l10n = AppLocalizations.of(context);
    final installer = ref.read(updateInstallerProvider);
    try {
      if (!await installer.allowed()) {
        _say(l10n.updateAllow);
        await installer.allow();
        return;
      }
      if (!mounted) return;
      setState(() {
        _step = UpdateStep.downloading;
        _done = 0;
      });
      await installer.install(
        url: release.url,
        size: release.size,
        sha256: release.sha256,
        progress: (step, done) {
          if (mounted) {
            setState(() {
              _step = step;
              _done = done;
            });
          }
        },
        failed: () => _say(l10n.updateFailed),
      );
    } on Exception {
      _say(l10n.updateFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = ref.watch(latestReleaseProvider).value;
    final installed = ref.watch(installedBuildProvider).value ?? 0;
    if (release == null || release.postId != widget.postId || installed <= 0) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    if (release.build <= installed) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          l10n.updateCurrent,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    final step = _step;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: step == null
          ? FilledButton.icon(
              onPressed: () => _update(release),
              icon: const Icon(Icons.system_update),
              label: Text(
                '${l10n.updateNow} · '
                '${(release.size / (1024 * 1024)).ceil()} Mo',
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                LinearProgressIndicator(
                  value: step == UpdateStep.downloading ? _done : null,
                ),
                Text(
                  step == UpdateStep.downloading
                      ? '${l10n.updateDownloading} ${(_done * 100).floor()} %'
                      : l10n.updateInstalling,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
