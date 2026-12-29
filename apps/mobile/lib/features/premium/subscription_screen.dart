import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/menu_font.dart';
import '../../l10n/app_localizations.dart';

/// What Premium will bring. Nothing can be bought yet, so there is no button
/// that pretends otherwise.
class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const white = TextStyle(color: Colors.white);
    Widget plan(String title, List<(IconData, String)> lines) => Card(
      margin: const EdgeInsets.fromLTRB(14, Spacing.m, 14, 0),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final (icon, text) in lines)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(icon, size: 20, color: scheme.primary),
                    Expanded(child: Text(text)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.subscription),
      body: MenuFont(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Spacing.l),
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(14, Spacing.m, 14, 0),
              padding: const EdgeInsets.all(Spacing.l),
              decoration: BoxDecoration(
                gradient: brandGradient(Brightness.light),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                spacing: 8,
                children: [
                  const Icon(
                    Icons.workspace_premium,
                    color: Color(0xFFFFD45C),
                    size: 56,
                  ),
                  Text(
                    'GudVib Premium',
                    style: white.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l10n.premiumSoon,
                    textAlign: TextAlign.center,
                    style: white,
                  ),
                ],
              ),
            ),
            plan(l10n.planFree, [
              (Icons.lock_outline, l10n.freeEncrypted),
              (Icons.videocam_outlined, l10n.freeVideo),
              (Icons.campaign_outlined, l10n.freeBroadcast),
              (Icons.timelapse, l10n.freeStatus),
            ]),
            plan('Premium', [
              (Icons.verified_outlined, l10n.premiumBadge),
              (Icons.videocam_outlined, l10n.premiumVideo),
              (Icons.campaign_outlined, l10n.premiumBroadcast),
              (Icons.timelapse, l10n.premiumStatus),
              (Icons.text_fields, l10n.premiumStyles),
            ]),
          ],
        ),
      ),
    );
  }
}
