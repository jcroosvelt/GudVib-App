import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../demo/demo_mode.dart';
import '../../features/premium/premium.dart';

/// The demo's Premium accounts, known there by their name alone.
const demoPremium = {'Marie Dérilus', 'Jean Baptiste'};

/// A name, followed by the verification badge of Premium accounts. It marks a
/// subscription, not a checked identity.
class PremiumName extends ConsumerWidget {
  const PremiumName(this.name, {super.key, this.username = '', this.style});

  final String name;
  final String username;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
      if ((ref.watch(premiumProvider).value?.contacts.contains(username) ??
              false) ||
          (ref.watch(demoModeProvider) && demoPremium.contains(name)))
        const Padding(
          padding: EdgeInsets.only(left: 4),
          child: Icon(
            Icons.verified,
            size: 16,
            color: Color(0xFF1D9BF0),
            semanticLabel: 'Compte Premium',
          ),
        ),
    ],
  );
}
