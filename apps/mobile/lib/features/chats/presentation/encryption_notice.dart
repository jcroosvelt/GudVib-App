import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Says at the start of a conversation what encryption means, in plain words,
/// including what it does not protect.
class EncryptionNotice extends StatelessWidget {
  const EncryptionNotice(this.name, {this.group = false, super.key});

  /// The other person.
  final String name;

  /// In a group, the words speak of its members instead.
  final bool group;

  void _explain(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final what = group ? l10n.groupEncryptionWhat : l10n.encryptionWhat(name);
    final limits = group
        ? l10n.groupEncryptionLimits
        : l10n.encryptionLimits(name);
    Widget point(IconData icon, String title, String body) => ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(body),
    );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: Spacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.encryptionTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: Spacing.s),
              point(Icons.lock_outline, l10n.encryptionWhatTitle, what),
              point(
                Icons.cloud_off_outlined,
                l10n.encryptionServerTitle,
                l10n.encryptionServer,
              ),
              point(
                Icons.verified_user_outlined,
                l10n.encryptionCheckTitle,
                l10n.encryptionCheck,
              ),
              point(Icons.info_outline, l10n.encryptionLimitsTitle, limits),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.m),
      child: Material(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _explain(context),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text.rich(
              TextSpan(
                children: [
                  const WidgetSpan(child: Icon(Icons.lock, size: 14)),
                  TextSpan(
                    text:
                        ' ${group ? l10n.groupEncryptionNotice : l10n.encryptionNotice(name)} ',
                  ),
                  TextSpan(
                    text: l10n.learnMore,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
