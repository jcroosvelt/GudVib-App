import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Asked when making a group: private, or public for anyone to join.
class GroupKindChoice extends StatelessWidget {
  const GroupKindChoice({
    required this.public,
    required this.onChanged,
    super.key,
  });

  final bool public;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.s, Spacing.m, 0),
      child: Column(
        spacing: 6,
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.lock_outline),
                  label: Text(l10n.groupPrivate),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.public),
                  label: Text(l10n.groupPublic),
                ),
              ],
              selected: {public},
              onSelectionChanged: (chosen) => onChanged(chosen.first),
            ),
          ),
          Text(
            public ? l10n.publicGroupHint : l10n.privateGroupHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
