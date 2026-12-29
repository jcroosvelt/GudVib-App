import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Asked extends DemoAccountRepository {
  var asking = [const Contact('nadia', 'Nadia Pierre')];

  @override
  Future<List<Contact>> requests() async => asking;

  @override
  Future<void> removeContact(String username) async =>
      asking = [...asking.where((c) => c.username != username)];
}

void main() {
  testWidgets('a connection request comes among the chats, as a message', (
    tester,
  ) async {
    await pumpApp(
      tester,
      overrides: [accountRepositoryProvider.overrideWithValue(_Asked())],
    );
    expect(find.text('Nadia Pierre'), findsOneWidget);
    expect(find.text('@nadia vous demande de vous connecter'), findsOneWidget);
    // The tab says that something is new.
    expect(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('1')),
      findsOneWidget,
    );
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();
    expect(find.text('Nadia Pierre'), findsNothing);
    expect(find.text('Aucune discussion pour le moment'), findsNothing);
  });
}
