import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../auth/data/session_store.dart';

const freeBroadcast = 200;

/// Premium has no limit in practice.
const premiumBroadcast = 100000;

/// Most people one broadcast of this account can reach.
int maxBroadcast = freeBroadcast;

/// Something written once to a list.
class BroadcastSent {
  const BroadcastSent({
    required this.text,
    required this.at,
    this.copies = const [],
    this.scheduled,
  });

  final String text;
  final DateTime at;

  /// The message each person got: its conversation and its id.
  final List<(String, String)> copies;

  /// The scheduled send it comes from: its copies carry its id.
  final String? scheduled;

  Map<String, Object?> toJson() => {
    'text': text,
    'at': at.toIso8601String(),
    if (copies.isNotEmpty)
      'copies': [
        for (final (chat, message) in copies) [chat, message],
      ],
    'scheduled': ?scheduled,
  };

  static BroadcastSent fromJson(Map<String, Object?> json) => BroadcastSent(
    text: json['text']! as String,
    at: DateTime.parse(json['at']! as String),
    copies: [
      for (final copy in json['copies'] as List? ?? const [])
        ((copy as List)[0] as String, copy[1] as String),
    ],
    scheduled: json['scheduled'] as String?,
  );
}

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

  /// What I sent, oldest first.
  final List<BroadcastSent> sent;

  /// When it was last written to, or else made.
  DateTime get at =>
      sent.lastOrNull?.at ??
      DateTime.fromMicrosecondsSinceEpoch(int.tryParse(id) ?? 0);

  Broadcast adding(BroadcastSent message) {
    final all = [...sent, message];
    return Broadcast(
      id: id,
      name: name,
      members: members,
      sent: all.length > 50 ? all.sublist(all.length - 50) : all,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'members': members,
    'sent': [for (final message in sent) message.toJson()],
  };

  static Broadcast fromJson(Map<String, Object?> json) => Broadcast(
    id: json['id']! as String,
    name: json['name']! as String,
    members: (json['members']! as List).cast<String>(),
    sent: [
      for (final m in json['sent'] as List? ?? const [])
        BroadcastSent.fromJson((m as Map).cast()),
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
