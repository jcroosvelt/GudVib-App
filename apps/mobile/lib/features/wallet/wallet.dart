// The follow-up of a group's contributions and expenses. The server keeps the
// figures and computes the balance; GudVib holds no money. Amounts are whole
// numbers of the currency's smallest unit, never fractions.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../auth/auth_controller.dart';
import '../auth/data/remote_auth_repository.dart';

const currencies = [
  'HTG',
  'USD',
  'EUR',
  'CAD',
  'DOP',
  'BRL',
  'MXN',
  'GBP',
  'CHF',
  'XOF',
  'XAF',
  'CLP',
];

int decimalsOf(String currency) =>
    const {'XOF', 'XAF', 'CLP'}.contains(currency) ? 0 : 2;

String money(int minor, String currency, String locale) {
  final decimals = decimalsOf(currency);
  return NumberFormat.currency(
    locale: locale,
    name: currency,
    symbol: currency,
    decimalDigits: decimals,
  ).format(decimals == 0 ? minor : minor / 100);
}

/// What was typed, in the smallest unit; null when it is not an amount.
int? parseMoney(String typed, String currency) {
  final decimals = decimalsOf(currency);
  final text = typed.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final found = RegExp(r'^(\d{1,10})(?:\.(\d*))?$').firstMatch(text);
  if (found == null) return null;
  final part = found[2] ?? '';
  if (part.length > decimals) return null;
  final minor = int.parse('${found[1]}${part.padRight(decimals, '0')}');
  return minor > 0 && minor <= 1000000000000 ? minor : null;
}

class WalletSummary {
  WalletSummary.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      title = json['title']! as String,
      currency = json['currency']! as String,
      goal = json['goal'] as int?,
      confirmed = json['confirmed']! as int,
      spent = json['spent']! as int,
      balance = json['balance']! as int,
      closed = json['closed'] == true;

  final String id;
  final String title;
  final String currency;
  final int? goal;

  /// Confirmed contributions only.
  final int confirmed;
  final int spent;
  final int balance;
  final bool closed;
}

class WalletLine {
  WalletLine.fromJson(Map<String, Object?> json)
    : id = json['id'] as String? ?? '',
      name = json['name'] as String? ?? '',
      amount = json['amount'] as int?,
      text = (json['note'] ?? json['label'] ?? json['action'] ?? '') as String,
      status = json['status'] as String? ?? '',
      mine = json['mine'] == true,
      voided = json['voided'] == true,
      receipt = json['receiptMessageId'] as String?,
      at = DateTime.parse(json['at']! as String).toLocal();

  final String id;
  final String name;
  final int? amount;

  /// The note, the label of an expense, or what was done.
  final String text;
  final String status;
  final bool mine;
  final bool voided;
  final String? receipt;
  final DateTime at;
}

class Wallet extends WalletSummary {
  Wallet.fromJson(super.json)
    : description = json['description']! as String,
      deadline = DateTime.tryParse(json['deadline'] as String? ?? ''),
      pending = json['pending']! as int,
      manage = json['manage'] == true,
      contributions = _lines(json['contributions']),
      expenses = _lines(json['expenses']),
      journal = _lines(json['journal']),
      super.fromJson();

  final String description;
  final DateTime? deadline;

  /// Declared and not confirmed: not money collected.
  final int pending;
  final bool manage;
  final List<WalletLine> contributions;
  final List<WalletLine> expenses;
  final List<WalletLine> journal;

  static List<WalletLine> _lines(Object? json) => [
    for (final line in json! as List)
      WalletLine.fromJson(line as Map<String, Object?>),
  ];
}

class WalletRepository {
  WalletRepository(this._session);

  final RemoteAuthRepository _session;

  Future<Map<String, Object?>> _get(String path) => _session.authorised(
    (token) => _session.client.getJson(path, token: token),
  );

  Future<Map<String, Object?>> _post(
    String path, [
    Map<String, Object?>? body,
  ]) => _session.authorised(
    (token) => _session.client.postJson(path, token: token, body: body),
  );

  Future<List<WalletSummary>> list(String chatId) async => [
    for (final line
        in (await _get('chats/$chatId/wallets'))['wallets']! as List)
      WalletSummary.fromJson(line as Map<String, Object?>),
  ];

  Future<Wallet> read(String id) async =>
      Wallet.fromJson(await _get('wallets/$id'));

  /// [id] is chosen here, so that sending twice writes once.
  Future<Wallet> create(
    String chatId, {
    required String id,
    required String title,
    required String currency,
    String description = '',
    int? goal,
    DateTime? deadline,
  }) async => Wallet.fromJson(
    await _post('chats/$chatId/wallets', {
      'id': id,
      'title': title,
      'currency': currency,
      'description': description,
      'goal': ?goal,
      'deadline': ?deadline?.toIso8601String().substring(0, 10),
    }),
  );

  Future<Wallet> contribute(
    String wallet, {
    required String id,
    required int amount,
    String note = '',
  }) async => Wallet.fromJson(
    await _post('wallets/$wallet/contributions', {
      'id': id,
      'amount': amount,
      'note': note,
    }),
  );

  Future<Wallet> decide(String wallet, String line, bool confirmed) async =>
      Wallet.fromJson(
        await _post('wallets/$wallet/contributions/$line/decide', {
          'confirmed': confirmed,
        }),
      );

  Future<Wallet> withdraw(String wallet, String line) async => Wallet.fromJson(
    await _session.authorised(
      (token) => _session.client.deleteJson(
        'wallets/$wallet/contributions/$line',
        token: token,
      ),
    ),
  );

  Future<Wallet> spend(
    String wallet, {
    required String id,
    required int amount,
    required String label,
    String? receipt,
  }) async => Wallet.fromJson(
    await _post('wallets/$wallet/expenses', {
      'id': id,
      'amount': amount,
      'label': label,
      'receiptMessageId': ?receipt,
    }),
  );

  Future<Wallet> voidExpense(String wallet, String line) async =>
      Wallet.fromJson(await _post('wallets/$wallet/expenses/$line/void'));

  Future<Wallet> close(String wallet) async =>
      Wallet.fromJson(await _post('wallets/$wallet/close'));
}

/// Null without a signed-in account on a server: nothing is then offered.
final walletRepositoryProvider = Provider<WalletRepository?>((ref) {
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository ? WalletRepository(session) : null;
});
