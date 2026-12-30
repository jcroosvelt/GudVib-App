import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../chats/chats_controller.dart';
import 'copy_sync.dart';
import 'data/backup_service.dart';
import 'data/phone_copy.dart';

/// The encrypted copy of the conversations: to move to another device, or to
/// get them back after losing this one.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  BackupStatus? _status;
  var _busy = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final backups = ref.read(backupProvider);
    if (backups == null) return;
    try {
      final status = await backups.status();
      if (mounted) {
        setState(() {
          _status = status;
          _failed = false;
        });
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function(BackupRepository) action) async {
    final backups = ref.read(backupProvider);
    if (backups == null || _busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await action(backups);
    } on BackupError catch (error) {
      if (mounted) {
        _say(switch (error.problem) {
          BackupProblem.wrongKey => l10n.backupWrongKey,
          BackupProblem.none => l10n.backupNone,
          BackupProblem.unavailable => l10n.backupFailed,
          BackupProblem.denied => l10n.backupDriveDenied,
        });
      }
    } on Exception {
      if (mounted) _say(l10n.backupFailed);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  Future<bool> _confirm(String question, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _showKey(String key) {
    final l10n = AppLocalizations.of(context);
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupKeyTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Spacing.m,
            children: [
              SelectableText(
                key,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 18,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(l10n.backupKeyWarning),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(l10n.copy),
            onPressed: () => Clipboard.setData(ClipboardData(text: key)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.backupKeyNoted),
          ),
        ],
      ),
    );
  }

  Future<void> _enable() async {
    final l10n = AppLocalizations.of(context);
    if (_status?.savedAt != null &&
        !await _confirm(l10n.backupReplaceQuestion, l10n.backupReplace)) {
      return;
    }
    await _run((backups) async {
      final key = await backups.enable();
      if (mounted) await _showKey(key);
    });
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final key = await showDialog<String>(
      context: context,
      builder: (context) => const _KeyDialog(),
    );
    if (key == null) return;
    await _run((backups) async {
      final added = await backups.restore(key);
      await ref.read(chatsProvider.notifier).refresh();
      if (mounted) _say(l10n.backupRestored(added));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    // Ready once the conversations of this device are.
    ref.listen(backupProvider, (_, _) => _load());
    final status = _status;
    final saved = status?.savedAt?.toLocal();
    return BrandScaffold(
      title: Text(l10n.backupTitle),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.l),
        children: [
          if (ref.watch(phoneCopyOfferedProvider)) ...[
            const _PhoneSection(),
            const Divider(height: Spacing.l * 2),
          ],
          if (!ref.watch(driveOfferedProvider))
            Text(l10n.backupNeedsDrive, textAlign: TextAlign.center)
          else if (status == null)
            Center(
              child: _failed
                  ? TextButton(onPressed: _load, child: Text(l10n.retry))
                  : const CircularProgressIndicator(),
            )
          else ...[
            Icon(
              status.enabled && !status.needsAccess
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: Spacing.m),
            Text(
              saved == null
                  ? l10n.backupNever
                  : l10n.backupSavedAt(
                      '${dates.formatMediumDate(saved)} · '
                      '${TimeOfDay.fromDateTime(saved).format(context)}',
                    ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: Spacing.m),
            Text(l10n.backupExplain, textAlign: TextAlign.center),
            const SizedBox(height: Spacing.l),
            ListTile(
              leading: const Icon(Icons.add_to_drive),
              title: const Text('Google Drive'),
              subtitle: Text(l10n.backupOnDriveHint),
            ),
            const SizedBox(height: Spacing.m),
            if (_busy) const LinearProgressIndicator(),
            if (status.needsAccess)
              FilledButton.icon(
                onPressed: _busy ? null : () => _run((b) => b.allow()),
                icon: const Icon(Icons.add_to_drive),
                label: Text(l10n.backupDriveAllow),
              )
            else if (status.enabled) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _run((b) => b.backupNow()),
                icon: const Icon(Icons.backup_outlined),
                label: Text(l10n.backupNow),
              ),
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: Text(l10n.backupShowKey),
                onTap: () => _run((b) async {
                  final key = await b.key();
                  if (key != null && mounted) await _showKey(key);
                }),
              ),
            ] else
              FilledButton.icon(
                onPressed: _busy ? null : _enable,
                icon: const Icon(Icons.lock_outline),
                label: Text(l10n.backupEnable),
              ),
            if (status.savedAt != null)
              ListTile(
                enabled: !status.needsAccess,
                leading: const Icon(Icons.restore),
                title: Text(l10n.backupRestore),
                onTap: _busy ? null : _restore,
              ),
            if (status.savedAt != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.backupDelete),
                onTap: _busy
                    ? null
                    : () async {
                        if (await _confirm(
                          l10n.backupDeleteQuestion,
                          l10n.backupDelete,
                        )) {
                          await _run((b) => b.disable());
                        }
                      },
              ),
          ],
        ],
      ),
    );
  }
}

/// The copy kept in a folder of this phone.
class _PhoneSection extends ConsumerStatefulWidget {
  const _PhoneSection();

  @override
  ConsumerState<_PhoneSection> createState() => _PhoneSectionState();
}

class _PhoneSectionState extends ConsumerState<_PhoneSection> {
  CopyStatus? _status;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final copy = ref.read(phoneCopyProvider);
    if (copy == null) return;
    try {
      final status = await copy.status();
      if (mounted) setState(() => _status = status);
    } on Exception {
      // Shown without a folder: choosing one says what is wrong.
    }
  }

  Future<void> _run(Future<void> Function(PhoneCopy) action) async {
    final copy = ref.read(phoneCopyProvider);
    if (copy == null || _busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(copy);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupFailed)));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    ref.listen(phoneCopyProvider, (_, _) => _load());
    final folder = _status?.folder;
    final saved = _status?.savedAt?.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.phoneCopyTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: Spacing.s),
        Text(l10n.phoneCopyExplain),
        if (folder != null)
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(folder),
            subtitle: Text(
              saved == null
                  ? l10n.backupNever
                  : l10n.backupSavedAt(
                      '${dates.formatMediumDate(saved)} · '
                      '${TimeOfDay.fromDateTime(saved).format(context)}',
                    ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.s),
            child: Text(l10n.phoneCopyHint),
          ),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: Spacing.s),
        if (folder != null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _run((copy) => copy.save()),
            icon: const Icon(Icons.save_outlined),
            label: Text(l10n.backupNow),
          ),
        TextButton(
          onPressed: _busy
              ? null
              : () => _run((copy) => chooseCopyFolder(context, ref, copy)),
          child: Text(l10n.phoneCopyChoose),
        ),
      ],
    );
  }
}

class _KeyDialog extends StatefulWidget {
  const _KeyDialog();

  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.backupRestore),
      content: TextField(
        controller: _key,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        maxLength: 80,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: l10n.backupKeyTitle),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _key.text),
          child: Text(l10n.backupRestoreAction),
        ),
      ],
    );
  }
}
