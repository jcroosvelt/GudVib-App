import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/wallet/wallet.dart';
import 'package:gudvib/features/wallet/wallet_screens.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Map<String, Object?> walletJson({bool manage = true, bool closed = false}) => {
  'id': 'w',
  'title': 'Voyage à Jacmel',
  'currency': 'HTG',
  'goal': 5000000,
  'confirmed': 1500000,
  'spent': 400000,
  'balance': 1100000,
  'closed': closed,
  'description': 'Bus et repas',
  'deadline': '2027-03-31',
  'pending': 250000,
  'manage': manage,
  'contributions': [
    {
      'id': 'c1',
      'name': 'Nadège',
      'mine': false,
      'amount': 250000,
      'note': '',
      'status': 'pending',
      'at': '2027-01-04T10:00:00.000Z',
    },
    {
      'id': 'c2',
      'name': 'Jean-Baptiste',
      'mine': true,
      'amount': 1500000,
      'note': 'en espèces',
      'status': 'confirmed',
      'at': '2027-01-03T10:00:00.000Z',
    },
  ],
  'expenses': [
    {
      'id': 'e1',
      'name': 'Jean-Baptiste',
      'amount': 400000,
      'label': 'Acompte du bus',
      'receiptMessageId': null,
      'voided': false,
      'at': '2027-01-05T10:00:00.000Z',
    },
  ],
  'journal': [
    {
      'name': 'Nadège',
      'action': 'declared',
      'amount': 250000,
      'at': '2027-01-04T10:00:00.000Z',
    },
  ],
};

class FakeWallets implements WalletRepository {
  FakeWallets({this.manage = true});

  final bool manage;
  final decided = <String>[];

  @override
  Future<Wallet> read(String id) async =>
      Wallet.fromJson(walletJson(manage: manage));

  @override
  Future<Wallet> decide(String wallet, String line, bool confirmed) async {
    decided.add('$line $confirmed');
    return Wallet.fromJson(walletJson(manage: manage));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget app(WalletRepository repository) => ProviderScope(
  overrides: [walletRepositoryProvider.overrideWithValue(repository)],
  child: const MaterialApp(
    locale: Locale('fr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: WalletScreen('chat', 'w'),
  ),
);

void main() {
  test('amounts are whole numbers of the smallest unit', () {
    expect(parseMoney('12', 'USD'), 1200);
    expect(parseMoney('12,5', 'USD'), 1250);
    expect(parseMoney(' 1 000.05 ', 'HTG'), 100005);
    expect(parseMoney('0.1', 'USD'), 10);
    expect(parseMoney('12.345', 'USD'), isNull);
    expect(parseMoney('12.5', 'XOF'), isNull);
    expect(parseMoney('12', 'XOF'), 12);
    expect(parseMoney('0', 'USD'), isNull);
    expect(parseMoney('-3', 'USD'), isNull);
    expect(parseMoney('douze', 'USD'), isNull);
    expect(money(1250, 'USD', 'en'), contains('12.50'));
    expect(money(12, 'XOF', 'en'), contains('12'));
    expect(money(12, 'XOF', 'en'), isNot(contains('.')));
  });

  testWidgets('a manager confirms what is waiting', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final wallets = FakeWallets();
    await tester.pumpWidget(app(wallets));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne détient pas les fonds'), findsOneWidget);
    // Only one line waits; a confirmed one offers nothing more.
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Nadège'),
        matching: find.byType(PopupMenuButton<String>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer la réception'));
    await tester.pumpAndSettle();
    expect(wallets.decided, ['c1 true']);
  });

  testWidgets('a member may only contribute', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(FakeWallets(manage: false)));
    await tester.pumpAndSettle();
    expect(find.text('Contribuer'), findsOneWidget);
    expect(find.text('Dépense'), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
  });
}
