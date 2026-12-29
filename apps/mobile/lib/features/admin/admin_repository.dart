import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/remote_auth_repository.dart';
import 'demo_admin_repository.dart';

/// One row of the server: the screens read the fields they show.
typedef AdminRow = Map<String, Object?>;

extension AdminRowFields on AdminRow {
  String text(String key) => this[key] is String ? this[key]! as String : '';
  int number(String key) => this[key] is num ? (this[key]! as num).toInt() : 0;
  bool flag(String key) => this[key] == true;
  List<AdminRow> rows(String key) => [
    for (final item in this[key] as List? ?? const [])
      if (item is AdminRow) item,
  ];

  /// The day a date of the server falls on, here.
  String day(String key) {
    final date = DateTime.tryParse(text(key))?.toLocal();
    if (date == null) return '';
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }
}

/// The calls of the administration. They throw `AuthFailure`.
abstract interface class AdminRepository {
  Future<AdminRow> get(String path);

  Future<void> post(String path, [AdminRow? body]);

  Future<void> patch(String path, AdminRow body);

  Future<void> put(String path, AdminRow body);

  Future<void> delete(String path);
}

class RemoteAdminRepository implements AdminRepository {
  RemoteAdminRepository(this._session);

  final RemoteAuthRepository _session;

  @override
  Future<AdminRow> get(String path) {
    final uri = Uri.parse(path);
    return _session.authorised(
      (token) => _session.client.getJson(
        uri.path,
        query: uri.hasQuery ? uri.queryParameters : null,
        token: token,
      ),
    );
  }

  @override
  Future<void> post(String path, [AdminRow? body]) => _session.authorised(
    (token) => _session.client.postJson(path, token: token, body: body),
  );

  @override
  Future<void> patch(String path, AdminRow body) => _session.authorised(
    (token) => _session.client.patchJson(path, token: token, body: body),
  );

  @override
  Future<void> put(String path, AdminRow body) => _session.authorised(
    (token) => _session.client.putJson(path, token: token, body: body),
  );

  @override
  Future<void> delete(String path) => _session.authorised(
    (token) => _session.client.deleteJson(path, token: token),
  );
}

/// Null without a server session, outside the demonstration.
final adminRepositoryProvider = Provider<AdminRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAdminRepository();
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository && session.api != null
      ? RemoteAdminRepository(session)
      : null;
});

/// Whether this account runs the service. The server decides, and checks every
/// call again: this only shows the button.
final isAdminProvider = FutureProvider<bool>(retry: (_, _) => null, (
  ref,
) async {
  if (ref.watch(authProvider) is! SignedIn) return false;
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) return false;
  try {
    return (await repository.get('me/role')).flag('admin');
  } on Exception {
    return false;
  }
});

/// The news of the team that are still up.
final announcementsProvider = FutureProvider<List<AdminRow>>(
  retry: (_, _) => null,
  (ref) async {
    if (ref.watch(authProvider) is! SignedIn) return const [];
    final repository = ref.watch(adminRepositoryProvider);
    if (repository == null) return const [];
    try {
      return (await repository.get('announcements')).rows('items');
    } on Exception {
      return const [];
    }
  },
);
