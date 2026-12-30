// Premium: what the server says this account and its connections have, and how
// it is paid. The price and the confirmation come from the server alone.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../core/network/api_client.dart';
import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import '../broadcast/broadcasts.dart';
import '../media/data/media_models.dart';

/// The means of payment, the card first.
const paymentMethods = ['carte', 'moncash', 'natcash', 'kashpaw'];

/// A price in US dollars, written as the reader writes numbers. Everyone sees
/// prices in dollars; the server turns them into gourdes to be paid.
String dollars(int cents, String locale) => NumberFormat.currency(
  locale: locale,
  symbol: r'$',
  decimalDigits: cents % 100 == 0 ? 0 : 2,
).format(cents / 100);

class PremiumPlan {
  const PremiumPlan(this.code, this.months, this.usdCents);

  final String code;
  final int months;

  final int usdCents;

  static PremiumPlan? fromJson(Object? json) {
    if (json case {
      'code': final String code,
      'months': final int months,
      'amountUsdCents': final int cents,
    }) {
      return PremiumPlan(code, months, cents);
    }
    return null;
  }
}

class PremiumState {
  const PremiumState({
    this.available = false,
    this.plans = const [],
    this.until,
    this.pending = false,
    this.contacts = const {},
    this.unavailable = const {},
  });

  factory PremiumState.fromJson(Map<String, Object?> json) => PremiumState(
    available: json['available'] == true,
    plans: [
      for (final plan in json['plans'] as List? ?? const [])
        ?PremiumPlan.fromJson(plan),
    ],
    until: DateTime.tryParse('${json['until']}')?.toLocal(),
    pending: json['pending'] == true,
    contacts: {...(json['contacts'] as List? ?? const []).whereType<String>()},
    unavailable: {
      ...(json['unavailable'] as List? ?? const []).whereType<String>(),
    },
  );

  /// Whether a payment can be started.
  final bool available;
  final List<PremiumPlan> plans;
  final DateTime? until;

  /// A payment was opened and is not confirmed yet.
  final bool pending;

  /// Usernames of my connections who are Premium.
  final Set<String> contacts;

  /// Means of payment the server has closed for now.
  final Set<String> unavailable;

  bool get active => until?.isAfter(DateTime.now()) ?? false;
}

/// A payment opened at the provider.
typedef PaymentPage = ({String order, Uri url});

abstract interface class PremiumRepository {
  Future<PremiumState> state();

  Future<PaymentPage> order(String plan, String method);

  /// Asks the server to confirm an order with the provider.
  Future<PremiumState> check(String order);

  /// Uses a gift code given by the operator.
  Future<PremiumState> redeem(String code);
}

class RemotePremiumRepository implements PremiumRepository {
  RemotePremiumRepository(this._session);

  final RemoteAuthRepository _session;

  ApiClient get _api => _session.client;

  @override
  Future<PremiumState> state() async => PremiumState.fromJson(
    await _session.authorised((token) => _api.getJson('premium', token: token)),
  );

  @override
  Future<PaymentPage> order(String plan, String method) async {
    final body = await _session.authorised(
      (token) => _api.postJson(
        'premium/orders',
        token: token,
        body: {'plan': plan, 'method': method},
        // The provider may take a while to open its page.
        timeout: const Duration(seconds: 25),
      ),
    );
    final url = Uri.tryParse('${body['url']}');
    final id = body['id'];
    // Money is only ever typed on a protected page.
    if (url == null || url.scheme != 'https' || id is! String) {
      throw AuthFailure(AuthFailureReason.server);
    }
    return (order: id, url: url);
  }

  @override
  Future<PremiumState> redeem(String code) async => PremiumState.fromJson(
    await _session.authorised(
      (token) =>
          _api.postJson('premium/redeem', token: token, body: {'code': code}),
    ),
  );

  @override
  Future<PremiumState> check(String order) async => PremiumState.fromJson(
    await _session.authorised(
      (token) => _api.postJson(
        'premium/orders/$order/check',
        token: token,
        timeout: const Duration(seconds: 25),
      ),
    ),
  );
}

/// The demo shows the screen; nothing can be paid in it.
class DemoPremiumRepository implements PremiumRepository {
  static const shown = PremiumState(
    unavailable: {'carte'},
    available: true,
    plans: [PremiumPlan('mois', 1, 399), PremiumPlan('an', 12, 3900)],
    contacts: {'mariederilus', 'jeanbaptiste'},
  );

  @override
  Future<PremiumState> state() async => shown;

  @override
  Future<PaymentPage> order(String plan, String method) async =>
      throw AuthFailure(AuthFailureReason.notConfigured);

  @override
  Future<PremiumState> check(String order) async => shown;

  @override
  Future<PremiumState> redeem(String code) async =>
      throw AuthFailure(AuthFailureReason.notConfigured);
}

/// Null without a signed-in account on a server.
final premiumRepositoryProvider = Provider<PremiumRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return DemoPremiumRepository();
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository
      ? RemotePremiumRepository(session)
      : null;
});

/// For screens that only need to know whether to open something.
var premiumActive = false;

class PremiumController extends AsyncNotifier<PremiumState> {
  @override
  Future<PremiumState> build() async {
    final repository = ref.watch(premiumRepositoryProvider);
    return _apply(
      repository == null ? const PremiumState() : await repository.state(),
    );
  }

  /// Opens the limits this account has. The server checks them again.
  PremiumState _apply(PremiumState value) {
    premiumActive = value.active;
    maxMediaBytes = value.active ? premiumMediaBytes : freeMediaBytes;
    maxBroadcast = value.active ? premiumBroadcast : freeBroadcast;
    return value;
  }

  Future<void> redeem(String code) async {
    state = AsyncData(
      _apply(await ref.read(premiumRepositoryProvider)!.redeem(code)),
    );
  }

  Future<PremiumState> check(String order) async {
    final value = _apply(
      await ref.read(premiumRepositoryProvider)!.check(order),
    );
    state = AsyncData(value);
    return value;
  }
}

final premiumProvider = AsyncNotifierProvider<PremiumController, PremiumState>(
  PremiumController.new,
  retry: (_, _) => null,
);
