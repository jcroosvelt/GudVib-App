// Connection requests received: shown among the conversations, as a new
// message would be.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account_repository.dart';

/// Those waiting for this account's answer.
final requestsProvider = FutureProvider<List<Contact>>(
  (ref) => ref.watch(accountRepositoryProvider).requests(),
  retry: (_, _) => null,
);
