// The group's wallets, one wallet, and the two short forms.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/card_art.dart';
import '../../l10n/app_localizations.dart';
import '../account/failure_message.dart';
import '../admin/admin_widgets.dart' show Panel;
import '../auth/data/auth_repository.dart';
import '../chats/chats_controller.dart';
import '../chats/data/messaging.dart' show MessagingMedia, newId;
import '../media/data/media_models.dart';
import '../media/presentation/media_views.dart';
import '../media/presentation/pick_media.dart';
import 'wallet.dart';

Future<T?> _open<T>(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<T>(builder: (_) => screen));

String _day(BuildContext context, DateTime at) =>
    MaterialLocalizations.of(context).formatShortDate(at);

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
  child: Text(
    text,
    style: TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w700,
      fontSize: 14,
    ),
  ),
);

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));

String _why(AppLocalizations l10n, Object error) => error is AuthFailure
    ? failureMessage(l10n, error.reason)
    : l10n.serverError;

/// Waits, or says what went wrong with a way to try again.
Widget _waiting(BuildContext context, Object? error, VoidCallback retry) {
  final l10n = AppLocalizations.of(context);
  if (error == null) return const Center(child: CircularProgressIndicator());
  return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_why(l10n, error), textAlign: TextAlign.center),
        const SizedBox(height: Spacing.s),
        OutlinedButton(onPressed: retry, child: Text(l10n.retry)),
      ],
    ),
  );
}

/// The wallets of one group.
class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen(this.chatId, {super.key});

  final String chatId;

  static Future<void> open(BuildContext context, String chatId) =>
      _open<void>(context, WalletsScreen(chatId));

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  List<WalletSummary>? _wallets;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final wallets = await ref
          .read(walletRepositoryProvider)!
          .list(widget.chatId);
      if (mounted) setState(() => _wallets = wallets);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _view(String id) async {
    await _open<void>(context, WalletScreen(widget.chatId, id));
    if (mounted) await _load();
  }

  Future<void> _new() async {
    final id = await _open<String>(context, NewWalletScreen(widget.chatId));
    if (id != null && mounted) await _view(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final wallets = _wallets;
    return BrandScaffold(
      title: Text(l10n.walletsTitle),
      body: SafeArea(
        child: wallets == null
            ? _waiting(context, _error, _load)
            : Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        children: [
                          if (wallets.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(Spacing.m),
                              child: Text(
                                l10n.walletNone,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          for (final wallet in wallets)
                            Panel(
                              child: ListTile(
                                title: Text(
                                  wallet.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: wallet.closed
                                    ? Text(l10n.walletClosed)
                                    : null,
                                trailing: Text(
                                  money(
                                    wallet.balance,
                                    wallet.currency,
                                    locale,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: wallet.closed
                                        ? scheme.onSurfaceVariant
                                        : scheme.onSurface,
                                  ),
                                ),
                                onTap: () => _view(wallet.id),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _new,
                      child: Text(l10n.walletNew),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// One wallet: what is there, who gave, what was spent.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen(this.chatId, this.walletId, {super.key});

  final String chatId;
  final String walletId;

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  Wallet? _wallet;
  Object? _error;
  var _busy = false;

  WalletRepository get _repository => ref.read(walletRepositoryProvider)!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final wallet = await _repository.read(widget.walletId);
      if (mounted) setState(() => _wallet = wallet);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _change(Future<Wallet> Function() change) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final wallet = await change();
      if (mounted) setState(() => _wallet = wallet);
    } on Exception catch (error) {
      if (mounted) {
        _say(context, _why(l10n, error));
        // Someone else may have changed it meanwhile.
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _sure(String question) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(MaterialLocalizations.of(dialog).okButtonLabel),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _form(Wallet wallet, {required bool expense}) async {
    final changed = await _open<Wallet>(
      context,
      WalletEntryScreen(widget.chatId, wallet, expense: expense),
    );
    if (changed != null && mounted) setState(() => _wallet = changed);
  }

  /// The receipt is a photo of the conversation, readable where it arrived.
  Future<void> _receipt(String messageId) async {
    final l10n = AppLocalizations.of(context);
    final messaging = ref.read(chatsProvider).messaging;
    final media = ref
        .read(chatsProvider)
        .byId(widget.chatId)
        ?.message(messageId)
        ?.media;
    if (media == null || messaging == null) {
      _say(context, l10n.walletReceiptGone);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.s),
          child: MediaContent(media, () => messaging.mediaBytes(media)),
        ),
      ),
    );
  }

  Widget _figure(IconData icon, Color color, String label, String value) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Icon(icon, size: 18, color: color),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 11),
              ),
            ],
          ),
        ),
      );

  Widget _head(Wallet wallet, String Function(int) sum) {
    final l10n = AppLocalizations.of(context);
    const soft = TextStyle(color: Color(0xD9FFFFFF), fontSize: 12.5);
    final goal = wallet.goal;
    final deadline = wallet.deadline;
    final reached = goal == null
        ? 0.0
        : (wallet.confirmed / goal).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: CardArt(
        CardScene.wallet,
        radius: 24,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          wallet.closed
                              ? l10n.walletClosed
                              : l10n.walletBalance,
                          style: soft,
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            sum(wallet.balance),
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (wallet.description.isNotEmpty)
                          Text(wallet.description),
                      ],
                    ),
                  ),
                  if (goal != null)
                    ProgressRing(
                      reached,
                      size: 72,
                      color: const Color(0xFFFFCB45),
                      child: Text(
                        '${(reached * 100).floor()} %',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  _figure(
                    Icons.south_west,
                    const Color(0xFF7CF0BD),
                    l10n.walletConfirmed,
                    sum(wallet.confirmed),
                  ),
                  _figure(
                    Icons.north_east,
                    const Color(0xFFFF9A7A),
                    l10n.walletSpent,
                    sum(wallet.spent),
                  ),
                  _figure(
                    Icons.hourglass_top,
                    const Color(0xFFFFCB45),
                    l10n.walletPending,
                    sum(wallet.pending),
                  ),
                ],
              ),
              if (goal != null || deadline != null) const SizedBox(height: 10),
              if (goal != null) Text(l10n.walletGoalOf(sum(goal)), style: soft),
              if (deadline != null)
                Text(l10n.walletUntil(_day(context, deadline)), style: soft),
            ],
          ),
        ),
      ),
    );
  }

  /// The first letter of a name, on a colour that stays theirs.
  Widget _disc(String name) {
    final color = choiceColors[name.hashCode.abs() % choiceColors.length];
    return ExcludeSemantics(
      child: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.16),
        foregroundColor: color,
        child: Text(
          name.characters.take(1).toString().toUpperCase(),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _contribution(Wallet wallet, WalletLine line, String amount) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final waits = line.status == 'pending';
    final out = line.status == 'rejected' || line.status == 'withdrawn';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 10,
      leading: _disc(line.name),
      title: Text(line.name),
      subtitle: Text(
        [
          _day(context, line.at),
          if (waits) l10n.walletPending,
          if (line.status == 'rejected') l10n.walletRejected,
          if (line.status == 'withdrawn') l10n.walletWithdrawn,
          if (line.text.isNotEmpty) line.text,
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            amount,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: waits || out
                  ? scheme.onSurfaceVariant
                  : const Color(0xFF0A8A63),
              decoration: out ? TextDecoration.lineThrough : null,
            ),
          ),
          if (waits && !wallet.closed && (wallet.manage || line.mine))
            PopupMenuButton<String>(
              onSelected: (choice) => _change(
                () => choice == 'withdraw'
                    ? _repository.withdraw(wallet.id, line.id)
                    : _repository.decide(
                        wallet.id,
                        line.id,
                        choice == 'confirm',
                      ),
              ),
              itemBuilder: (_) => [
                if (wallet.manage) ...[
                  PopupMenuItem(
                    value: 'confirm',
                    child: Text(l10n.walletConfirm),
                  ),
                  PopupMenuItem(
                    value: 'reject',
                    child: Text(l10n.walletReject),
                  ),
                ],
                if (line.mine)
                  PopupMenuItem(
                    value: 'withdraw',
                    child: Text(l10n.walletWithdraw),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _expense(Wallet wallet, WalletLine line, String amount) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final receipt = line.receipt;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 10,
      leading: CircleAvatar(
        backgroundColor: const Color(0x1FE85D33),
        foregroundColor: const Color(0xFFD1481F),
        child: Icon(
          receipt == null ? Icons.shopping_bag_outlined : Icons.receipt_long,
          size: 20,
        ),
      ),
      title: Text(line.text),
      subtitle: Text(
        [
          _day(context, line.at),
          line.name,
          if (line.voided) l10n.walletVoided,
          if (receipt != null) l10n.walletReceiptSee,
        ].join(' · '),
      ),
      onTap: receipt == null ? null : () => _receipt(receipt),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            amount,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: line.voided
                  ? scheme.onSurfaceVariant
                  : const Color(0xFFD1481F),
              decoration: line.voided ? TextDecoration.lineThrough : null,
            ),
          ),
          if (wallet.manage && !wallet.closed && !line.voided)
            PopupMenuButton<String>(
              onSelected: (_) async {
                if (await _sure(l10n.walletVoidSure)) {
                  await _change(
                    () => _repository.voidExpense(wallet.id, line.id),
                  );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'void', child: Text(l10n.walletVoid)),
              ],
            ),
        ],
      ),
    );
  }

  String _done(AppLocalizations l10n, String action) => switch (action) {
    'opened' => l10n.walletDidOpen,
    'declared' => l10n.walletDidDeclare,
    'confirmed' => l10n.walletDidConfirm,
    'rejected' => l10n.walletDidReject,
    'withdrawn' => l10n.walletDidWithdraw,
    'spent' => l10n.walletDidSpend,
    'voided' => l10n.walletDidVoid,
    'closed' => l10n.walletDidClose,
    _ => action,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final wallet = _wallet;
    String sum(int minor) => money(minor, wallet!.currency, locale);
    return BrandScaffold(
      title: Text(wallet?.title ?? l10n.walletsTitle),
      actions: [
        if (wallet != null && wallet.manage && !wallet.closed)
          PopupMenuButton<String>(
            onSelected: (_) async {
              if (await _sure(l10n.walletCloseSure)) {
                await _change(() => _repository.close(wallet.id));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'close', child: Text(l10n.walletClose)),
            ],
          ),
      ],
      body: SafeArea(
        child: wallet == null
            ? _waiting(context, _error, _load)
            : Column(
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        children: [
                          _head(wallet, sum),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              l10n.walletNoFunds,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (wallet.contributions.isNotEmpty) ...[
                            _heading(context, l10n.walletContributions),
                            Panel(
                              child: Column(
                                children: [
                                  for (final line in wallet.contributions)
                                    _contribution(
                                      wallet,
                                      line,
                                      sum(line.amount!),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          if (wallet.expenses.isNotEmpty) ...[
                            _heading(context, l10n.walletExpenses),
                            Panel(
                              child: Column(
                                children: [
                                  for (final line in wallet.expenses)
                                    _expense(wallet, line, sum(line.amount!)),
                                ],
                              ),
                            ),
                          ],
                          Panel(
                            child: ExpansionTile(
                              shape: const Border(),
                              title: Text(
                                l10n.walletJournal,
                                style: const TextStyle(fontSize: 14.5),
                              ),
                              children: [
                                for (final line in wallet.journal)
                                  ListTile(
                                    dense: true,
                                    title: Text(
                                      '${line.name} ${_done(l10n, line.text)}',
                                    ),
                                    subtitle: Text(_day(context, line.at)),
                                    trailing: line.amount == null
                                        ? null
                                        : Text(sum(line.amount!)),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!wallet.closed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                      child: Row(
                        spacing: 10,
                        children: [
                          if (wallet.manage)
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                onPressed: () => _form(wallet, expense: true),
                                child: Text(l10n.walletExpense),
                              ),
                            ),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: () => _form(wallet, expense: false),
                              child: Text(l10n.walletContribute),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

InputDecoration _bare(String hint) => InputDecoration(
  hintText: hint,
  border: InputBorder.none,
  contentPadding: const EdgeInsets.all(16),
);

Widget _field(
  TextEditingController controller,
  String hint, {
  int max = 120,
  bool number = false,
  int lines = 1,
}) => Panel(
  child: TextField(
    controller: controller,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    textCapitalization: TextCapitalization.sentences,
    minLines: lines,
    maxLines: lines,
    inputFormatters: [LengthLimitingTextInputFormatter(max)],
    decoration: _bare(hint),
  ),
);

Widget _form(
  String title,
  List<Widget> fields, {
  required String? error,
  required String button,
  required VoidCallback? onSend,
  required BuildContext context,
}) => BrandScaffold(
  title: Text(title),
  body: SafeArea(
    child: Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: fields,
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              error,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 13,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: onSend,
            child: Text(button),
          ),
        ),
      ],
    ),
  ),
);

class NewWalletScreen extends ConsumerStatefulWidget {
  const NewWalletScreen(this.chatId, {super.key});

  final String chatId;

  @override
  ConsumerState<NewWalletScreen> createState() => _NewWalletScreenState();
}

class _NewWalletScreenState extends ConsumerState<NewWalletScreen> {
  final _id = newId();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _goal = TextEditingController();
  var _currency = currencies.first;
  DateTime? _deadline;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _goal.dispose();
    super.dispose();
  }

  Future<void> _date() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );
    if (day != null && mounted) setState(() => _deadline = day);
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final title = _title.text.trim();
    final goal = parseMoney(_goal.text, _currency);
    final error = title.isEmpty
        ? l10n.walletNeedsTitle
        : _goal.text.trim().isNotEmpty && goal == null
        ? l10n.walletBadAmount
        : null;
    setState(() {
      _error = error;
      _busy = error == null;
    });
    if (error != null) return;
    try {
      await ref
          .read(walletRepositoryProvider)!
          .create(
            widget.chatId,
            id: _id,
            title: title,
            currency: _currency,
            description: _description.text.trim(),
            goal: goal,
            deadline: _deadline,
          );
      if (mounted) Navigator.pop(context, _id);
    } on Exception catch (failure) {
      if (mounted) {
        setState(() {
          _error = _why(l10n, failure);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final deadline = _deadline;
    return _form(
      l10n.walletNew,
      context: context,
      error: _error,
      button: l10n.walletCreate,
      onSend: _busy ? null : _send,
      [
        _field(_title, l10n.walletTitleHint, max: 80),
        _field(_description, l10n.walletDescriptionHint, max: 500, lines: 3),
        _heading(context, l10n.walletCurrency),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButton<String>(
            value: _currency,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (final code in currencies)
                DropdownMenuItem(value: code, child: Text(code)),
            ],
            onChanged: (code) => setState(() => _currency = code!),
          ),
        ),
        _field(_goal, l10n.walletGoalHint, max: 14, number: true),
        Panel(
          child: ListTile(
            leading: Icon(Icons.event, color: scheme.primary),
            title: Text(
              deadline == null
                  ? l10n.walletDeadlineHint
                  : _day(context, deadline),
              style: const TextStyle(fontSize: 14.5),
            ),
            trailing: deadline == null
                ? null
                : IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .deleteButtonTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _deadline = null),
                  ),
            onTap: _date,
          ),
        ),
      ],
    );
  }
}

/// A contribution declared, or an expense written with its receipt.
class WalletEntryScreen extends ConsumerStatefulWidget {
  const WalletEntryScreen(
    this.chatId,
    this.wallet, {
    super.key,
    required this.expense,
  });

  final String chatId;
  final Wallet wallet;
  final bool expense;

  @override
  ConsumerState<WalletEntryScreen> createState() => _WalletEntryScreenState();
}

class _WalletEntryScreenState extends ConsumerState<WalletEntryScreen> {
  final _id = newId();
  final _amount = TextEditingController();
  final _text = TextEditingController();
  MediaDraft? _receipt;

  /// Set once the photo has left, so that trying again does not send it twice.
  String? _sent;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final media = await composeMedia(context, chatId: widget.chatId);
    if (media == null || !mounted) return;
    setState(() {
      _receipt = media.draft;
      _sent = null;
    });
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final amount = parseMoney(_amount.text, widget.wallet.currency);
    final text = _text.text.trim();
    final error = amount == null
        ? l10n.walletBadAmount
        : widget.expense && text.isEmpty
        ? l10n.walletNeedsLabel
        : null;
    setState(() {
      _error = error;
      _busy = error == null;
    });
    if (error != null) return;
    final repository = ref.read(walletRepositoryProvider)!;
    try {
      if (_receipt case final draft? when _sent == null) {
        final id = newId();
        await ref
            .read(chatsProvider.notifier)
            .sendMedia(
              widget.chatId,
              draft,
              caption: l10n.walletReceiptCaption(text),
              messageId: id,
            );
        _sent = id;
      }
      final wallet = widget.expense
          ? await repository.spend(
              widget.wallet.id,
              id: _id,
              amount: amount!,
              label: text,
              receipt: _sent,
            )
          : await repository.contribute(
              widget.wallet.id,
              id: _id,
              amount: amount!,
              note: text,
            );
      if (mounted) Navigator.pop(context, wallet);
    } on Exception catch (failure) {
      if (mounted) {
        setState(() {
          _error = _why(l10n, failure);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final expense = widget.expense;
    return _form(
      expense ? l10n.walletExpense : l10n.walletContribute,
      context: context,
      error: _error,
      button: expense ? l10n.walletSave : l10n.walletDeclare,
      onSend: _busy ? null : _send,
      [
        _field(
          _amount,
          l10n.walletAmountHint(widget.wallet.currency),
          max: 14,
          number: true,
        ),
        _field(
          _text,
          expense ? l10n.walletLabelHint : l10n.walletNoteHint,
          max: expense ? 120 : 200,
        ),
        if (expense)
          Panel(
            child: ListTile(
              leading: Icon(Icons.receipt_long, color: scheme.primary),
              title: Text(
                _receipt == null
                    ? l10n.walletReceiptAdd
                    : l10n.walletReceiptReady,
                style: const TextStyle(fontSize: 14.5),
              ),
              subtitle: Text(
                l10n.walletReceiptHint,
                style: const TextStyle(fontSize: 12),
              ),
              onTap: _attach,
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              l10n.walletDeclareHint,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ),
      ],
    );
  }
}
