import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';

void main() {
  test('the demo account exports and deletes without a server', () async {
    final account = DemoAccountRepository();
    expect((await account.exportData())['data'], isNotNull);
    await account.deleteAccount(username: 'demo');
  });
}
