import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/remote_auth_repository.dart';

/// A row as the server gives it.
typedef Json = Map<String, Object?>;

/// Calls of the administration space, and what every account hears from it.
class AdminRepository {
  const AdminRepository(this._session);

  final RemoteAuthRepository _session;

  Future<Json> read(String path, [Map<String, String>? query]) =>
      _session.authorised(
        (token) => _session.client.getJson(path, token: token, query: query),
      );

  Future<List<Json>> list(String path, [Map<String, String>? query]) async =>
      rows((await read(path, query))['items']);

  Future<void> post(String path, [Json? body]) => _session.authorised(
    (token) => _session.client.postJson(path, token: token, body: body),
  );

  Future<void> patch(String path, Json body) => _session.authorised(
    (token) => _session.client.patchJson(path, token: token, body: body),
  );

  Future<void> put(String path, Json body) => _session.authorised(
    (token) => _session.client.putJson(path, token: token, body: body),
  );

  Future<void> delete(String path) => _session.authorised(
    (token) => _session.client.deleteJson(path, token: token),
  );
}

List<Json> rows(Object? value) => [
  if (value is List)
    for (final row in value)
      if (row is Json) row,
];

/// Null in the demo and without a server.
final adminRepositoryProvider = Provider<AdminRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return null;
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository && session.api != null
      ? AdminRepository(session)
      : null;
});

/// Whether the signed-in account runs the service. Only shows the button: the
/// server checks every call again. Asked again each time the menu opens.
final isAdminProvider = FutureProvider.autoDispose<bool>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null || ref.watch(authProvider) is! SignedIn) return false;
  try {
    return (await repository.read('me'))['admin'] == true;
  } on Exception {
    return false;
  }
});

String day(Object? value) {
  final date = DateTime.tryParse(value as String? ?? '')?.toLocal();
  if (date == null) return '—';
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}
