import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/premium/premium.dart';

class _Store implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Server implements PremiumRepository {
  var up = true;

  @override
  Future<PremiumState> state() async => up
      ? PremiumState(until: DateTime.utc(2099, 12, 31))
      : throw AuthFailure(AuthFailureReason.offline);

  @override
  Future<PaymentPage> order(String plan, String method) =>
      throw UnimplementedError();

  @override
  Future<PremiumState> check(String order) => state();

  @override
  Future<PremiumState> redeem(String code) => state();
}

class _SignedIn extends AuthController {
  @override
  AuthState build() =>
      const SignedIn(Account(username: 'ann', displayName: 'Ann'));
}

void main() {
  test('a Premium account stays Premium without network', () async {
    final store = _Store();
    final server = _Server();
    ProviderContainer open() => ProviderContainer(
      overrides: [
        premiumRepositoryProvider.overrideWithValue(server),
        accountStoreProvider.overrideWithValue(store),
        authProvider.overrideWith(_SignedIn.new),
      ],
    );

    final first = open();
    addTearDown(first.dispose);
    expect((await first.read(premiumProvider.future)).active, isTrue);
    expect(premiumActive, isTrue);

    server.up = false;
    premiumActive = false;
    final later = open();
    addTearDown(later.dispose);
    expect((await later.read(premiumProvider.future)).active, isTrue);
    expect(premiumActive, isTrue);
    premiumActive = false;
  });
}
