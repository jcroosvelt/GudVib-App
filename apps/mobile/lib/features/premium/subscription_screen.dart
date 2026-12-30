import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/menu_font.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import '../browser/browser_screen.dart';
import 'premium.dart';

/// What Premium brings, and its payment: the card first. The money is typed on
/// the provider's page; GudVib only hears from its own server whether it came.
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  late final AppLifecycleListener _lifecycle;
  String? _plan;
  var _method = paymentMethods.first;

  /// The means chosen, or the first one open when that one is closed.
  String _open(Set<String> closed) => closed.contains(_method)
      ? paymentMethods.firstWhere((method) => !closed.contains(method))
      : _method;
  var _busy = false;

  /// The order opened from this screen.
  String? _order;

  @override
  void initState() {
    super.initState();
    // Back from the phone's browser or the wallet application.
    _lifecycle = AppLifecycleListener(onResume: _verify);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pay(PremiumPlan plan, String method) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final page = await ref
          .read(premiumRepositoryProvider)!
          .order(plan.code, method);
      _order = page.order;
      if (!mounted) return;
      await openLink(context, page.url);
      await _verify(quiet: true);
    } on AuthFailure {
      if (mounted) _say(l10n.payFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A code given by the operator, in place of a payment.
  Future<void> _gift() async {
    final l10n = AppLocalizations.of(context);
    final input = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.giftCode),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 16,
          textCapitalization: TextCapitalization.characters,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: Text(l10n.giftUse),
          ),
        ],
      ),
    );
    final typed = code?.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (typed == null || typed.isEmpty || !mounted) return;
    try {
      await ref.read(premiumProvider.notifier).redeem(typed);
      if (mounted) _say(l10n.giftDone);
    } on AuthFailure catch (error) {
      if (mounted) {
        _say(error.status == 409 ? l10n.giftUsed : l10n.giftInvalid);
      }
    }
  }

  /// Asks the server. [quiet] says nothing while the payment has not come.
  Future<void> _verify({bool quiet = true}) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final before = ref.read(premiumProvider).value?.until;
    try {
      final order = _order;
      final PremiumState value;
      if (order == null) {
        value = await ref.refresh(premiumProvider.future);
      } else {
        value = await ref.read(premiumProvider.notifier).check(order);
      }
      if (!mounted) return;
      final until = value.until;
      if (until != null && until != before) {
        _order = null;
        _say(l10n.payConfirmed);
      } else if (!quiet) {
        _say(l10n.payNotYet);
      }
    } on AuthFailure {
      if (mounted && !quiet) _say(l10n.payNotYet);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final premium = ref.watch(premiumProvider).value ?? const PremiumState();
    final until = premium.until;
    final plan =
        premium.plans.where((p) => p.code == _plan).firstOrNull ??
        premium.plans.firstOrNull;
    String price(PremiumPlan plan) =>
        dollars(plan.usdCents, Localizations.localeOf(context).toString());

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, Spacing.l, 20, Spacing.s),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    Widget choice({
      required bool chosen,
      required VoidCallback? onTap,
      required Widget title,
      Widget? subtitle,
      Widget? leading,
      Widget? trailing,
    }) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, Spacing.s),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: chosen ? scheme.primary : scheme.outlineVariant,
            width: chosen ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          selected: chosen,
          enabled: onTap != null,
          onTap: onTap,
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing:
              trailing ??
              (chosen ? Icon(Icons.check_circle, color: scheme.primary) : null),
        ),
      ),
    );

    Widget included(String title, List<String> lines) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(title),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Icon(Icons.check, size: 20, color: scheme.primary),
                Expanded(child: Text(line)),
              ],
            ),
          ),
      ],
    );

    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.subscription),
      body: MenuFont(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Spacing.l),
          children: [
            if (until != null)
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                leading: const Icon(Icons.verified, color: Color(0xFF1D9BF0)),
                title: Text(
                  l10n.premiumActiveUntil(
                    MaterialLocalizations.of(context).formatShortDate(until),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            if (premium.pending)
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(20, 8, 14, 0),
                leading: const Icon(Icons.hourglass_empty),
                title: Text(l10n.payPending),
                trailing: TextButton(
                  onPressed: () => _verify(quiet: false),
                  child: Text(l10n.payCheck),
                ),
              ),
            if (!premium.available)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, Spacing.l, 20, 0),
                child: Text(l10n.premiumSoon),
              )
            else if (plan != null) ...[
              heading('GudVib Premium'),
              for (final each in premium.plans)
                choice(
                  chosen: each.code == plan.code,
                  onTap: () => setState(() => _plan = each.code),
                  title: Text(
                    each.months == 12
                        ? l10n.premiumYear
                        : l10n.premiumMonths(each.months),
                  ),
                  trailing: Text(
                    price(each),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              heading(l10n.payMethod),
              for (final method in paymentMethods)
                choice(
                  chosen: method == _open(premium.unavailable),
                  onTap: premium.unavailable.contains(method)
                      ? null
                      : () => setState(() => _method = method),
                  leading: _MethodLogo(method),
                  subtitle: premium.unavailable.contains(method)
                      ? Text(l10n.payUnavailable)
                      : null,
                  title: Text(switch (method) {
                    'carte' => l10n.payCard,
                    'moncash' => 'MonCash',
                    'natcash' => 'NatCash',
                    _ => 'Kashpaw',
                  }),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, Spacing.s, 14, 0),
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _pay(plan, _open(premium.unavailable)),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.payAmount(price(plan))),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, Spacing.s, 20, 0),
                child: Text(
                  [
                    _open(premium.unavailable) == 'carte'
                        ? l10n.payCardNote
                        : l10n.payGourdesNote,
                    l10n.payNote,
                  ].join(' '),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            Center(
              child: TextButton.icon(
                onPressed: _gift,
                icon: const Icon(Icons.card_giftcard),
                label: Text(l10n.giftHave),
              ),
            ),
            included('Premium', [
              l10n.premiumBadge,
              l10n.premiumVideo,
              l10n.premiumBroadcast,
              l10n.premiumStatus,
              l10n.premiumStyles,
              l10n.premiumLive,
            ]),
            included(l10n.planFree, [
              l10n.freeEncrypted,
              l10n.freeVideo,
              l10n.freeBroadcast,
              l10n.freeStatus,
            ]),
          ],
        ),
      ),
    );
  }
}

/// The mark of a means of payment, on white so that its colours stay true in
/// the dark theme too.
class _MethodLogo extends StatelessWidget {
  const _MethodLogo(this.method);

  final String method;

  /// Those whose picture ships with the application.
  static const _pictures = {'carte', 'moncash', 'natcash', 'kashpaw'};

  @override
  Widget build(BuildContext context) => Container(
    width: 62,
    height: 40,
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE3E6EF)),
    ),
    child: _pictures.contains(method)
        ? Image.asset(
            'assets/payments/$method.png',
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          )
        : const Icon(
            Icons.account_balance_wallet_outlined,
            color: Color(0xFF5A6482),
          ),
  );
}
