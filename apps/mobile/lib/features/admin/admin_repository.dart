// Administration: what the server lets an administrator see and do. To anyone
// else these routes do not exist. No message is ever shown: the server cannot
// read any.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import 'admin_demo.dart';

typedef Json = Map<String, Object?>;

List<Json> _items(Json body) =>
    (body['items'] as List? ?? const []).cast<Json>();

class Announcement {
  const Announcement(this.id, this.title, this.body);

  factory Announcement.fromJson(Json json) =>
      Announcement('${json['id']}', '${json['title']}', '${json['body']}');

  final String id;
  final String title;
  final String body;
}

abstract interface class AdminRepository {
  Future<bool> isAdmin();

  /// Reads one of the administration pages; `items` holds the lists.
  Future<Json> read(String path, [Map<String, String>? query]);

  Future<Json> send(String method, String path, [Json? body]);

  /// What everyone sees at the moment.
  Future<List<Announcement>> announcements();
}

class RemoteAdminRepository implements AdminRepository {
  RemoteAdminRepository(this._session);

  final RemoteAuthRepository _session;

  ApiClient get _api => _session.client;

  @override
  Future<bool> isAdmin() async {
    try {
      // The answer is kept: the button is there without a network.
      await _session.cached(
        'admin-me',
        (token) => _api.getJson('admin/me', token: token),
      );
      return true;
    } on AuthFailure catch (error) {
      if (error.unreachable) rethrow;
      return false;
    }
  }

  @override
  Future<Json> read(String path, [Map<String, String>? query]) =>
      _session.authorised(
        (token) => _api.getJson(
          'admin/$path',
          query: query,
          token: token,
          // The state of the services asks each of them.
          timeout: const Duration(seconds: 25),
        ),
      );

  @override
  Future<Json> send(String method, String path, [Json? body]) =>
      _session.authorised(
        (token) => switch (method) {
          'PUT' => _api.putJson('admin/$path', body: body, token: token),
          'DELETE' => _api.deleteJson('admin/$path', token: token),
          _ => _api.postJson('admin/$path', body: body, token: token),
        },
      );

  @override
  Future<List<Announcement>> announcements() async => [
    for (final item in _items(
      await _session.cached(
        'announcements',
        (token) => _api.getJson('announcements', token: token),
      ),
    ))
      Announcement.fromJson(item),
  ];
}

/// Null without a signed-in account on a server.
final adminRepositoryProvider = Provider<AdminRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAdminRepository();
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository
      ? RemoteAdminRepository(session)
      : null;
});

/// Who is signed in: what was read for one account is not kept for the next.
final _who = Provider<String?>((ref) {
  if (ref.watch(demoModeProvider)) return 'demo';
  final auth = ref.watch(authProvider);
  return auth is SignedIn ? auth.account.username : null;
});

final isAdminProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(_who) == null) return false;
  return await ref.watch(adminRepositoryProvider)?.isAdmin() ?? false;
}, retry: retryWhileUnreachable);

final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  if (ref.watch(_who) == null) return [];
  try {
    return await ref.watch(adminRepositoryProvider)?.announcements() ?? [];
  } on AuthFailure catch (error) {
    if (error.unreachable) rethrow;
    // Without them the screen stays as it is.
    return [];
  }
}, retry: retryWhileUnreachable);

/// One administration page, named by its path and search.
final adminPageProvider = FutureProvider.autoDispose
    .family<Json, (String, String)>((ref, page) {
      final (path, search) = page;
      return ref
          .watch(adminRepositoryProvider)!
          .read(path, search.isEmpty ? null : {'q': search});
    }, retry: (_, _) => null);

List<Json> itemsOf(Json body, [String key = 'items']) =>
    (body[key] as List? ?? const []).cast<Json>();
