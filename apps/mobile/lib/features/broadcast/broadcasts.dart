import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../auth/data/session_store.dart';

const freeBroadcast = 200;

/// Premium has no limit in practice.
const premiumBroadcast = 100000;

/// Most people one broadcast of this account can reach.
int maxBroadcast = freeBroadcast;

/// A list of people who each receive, in their own conversation with me, what
/// I write once. The list stays on this device; nobody sees who else is in it.
class Broadcast {
  const Broadcast({
    required this.id,
    required this.name,
    required this.members,
    this.sent = const [],
  });

  final String id;
  final String name;

  /// Usernames.
  final List<String> members;

  /// What I sent, oldest first: text and when.
  final List<(String, DateTime)> sent;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'members': members,
    'sent': [
      for (final (text, at) in sent) {'text': text, 'at': at.toIso8601String()},
    ],
  };

  static Broadcast fromJson(Map<String, Object?> json) => Broadcast(
    id: json['id']! as String,
    name: json['name']! as String,
    members: (json['members']! as List).cast<String>(),
    sent: [
      for (final m in json['sent'] as List? ?? const [])
        ((m as Map)['text']! as String, DateTime.parse(m['at']! as String)),
    ],
  );
}

class BroadcastsController extends Notifier<List<Broadcast>> {
  final _store = const SecureSessionStore();
  var _key = '';

  @override
  List<Broadcast> build() {
    // Each account on this device has its own lists.
    final auth = ref.watch(authProvider);
    _key = auth is SignedIn ? 'gudvib.broadcasts.${auth.account.username}' : '';
    _restore(_key);
    return const [];
  }

  Future<void> _restore(String key) async {
    if (key.isEmpty) return;
    try {
      final raw = await _store.read(key);
      if (raw != null && ref.mounted && key == _key) {
        state = [
          for (final item in jsonDecode(raw) as List)
            Broadcast.fromJson(item as Map<String, Object?>),
        ];
      }
    } on Exception {
      // No storage here (tests): none yet.
    }
  }

  Future<void> save(Broadcast broadcast) => _write([
    broadcast,
    for (final other in state)
      if (other.id != broadcast.id) other,
  ]);

  Future<void> remove(String id) => _write([
    for (final other in state)
      if (other.id != id) other,
  ]);

  Future<void> _write(List<Broadcast> next) async {
    state = next;
    try {
      await _store.write(_key, jsonEncode([for (final b in next) b.toJson()]));
    } on Exception {
      // The list then lasts until the app closes.
    }
  }
}

final broadcastsProvider =
    NotifierProvider<BroadcastsController, List<Broadcast>>(
      BroadcastsController.new,
    );
