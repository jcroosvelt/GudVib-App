import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/admin/admin_demo.dart';
import 'package:gudvib/features/admin/admin_repository.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';

/// The server does not answer the first time, then does.
class _SlowStart extends DemoAdminRepository {
  var asked = 0;

  @override
  Future<bool> isAdmin() async {
    if (++asked == 1) throw AuthFailure(AuthFailureReason.server, 503);
    return true;
  }
}

void main() {
  test(
    'the administration button comes even if the server was slow to wake',
    () async {
      final repository = _SlowStart();
      final container = ProviderContainer(
        overrides: [
          demoModeProvider.overrideWithValue(true),
          adminRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final kept = container.listen(isAdminProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 2600));
      expect(repository.asked, 2);
      expect(kept.read().value, true);
    },
  );
}
