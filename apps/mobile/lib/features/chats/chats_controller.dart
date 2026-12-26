import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account_repository.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/session_store.dart';
import 'data/chat_models.dart';
import 'data/messaging.dart';
import '../../core/storage/blob_store.dart';

/// Pause after a failure.
const _retry = Duration(seconds: 4);

/// Looked at anyway, to erase what has disappeared.
const _sweep = Duration(seconds: 30);

class ChatsState {
  const ChatsState({
    this.messaging,
    this.conversations = const [],
    this.loading = true,
    this.failure,
  });

  /// Null while loading, and if this device cannot encrypt.
  final Messaging? messaging;
  final List<Conversation> conversations;
  final bool loading;
  final AuthFailureReason? failure;

  Conversation? byId(String id) =>
      conversations.where((c) => c.id == id).firstOrNull;
}

class ChatsController extends Notifier<ChatsState> {
  Timer? _timer;
  Future<bool>? _refreshing;

  @override
  ChatsState build() {
    // A new sign-in starts over.
    ref.watch(authProvider.select((state) => state is SignedIn));
    ref.onDispose(() => _timer?.cancel());
    _timer?.cancel();
    if (ref.read(authProvider) is! SignedIn) {
      return const ChatsState(loading: false);
    }
    _start();
    return const ChatsState();
  }

  Future<void> _start() async {
    try {
      final keys = await ref.read(deviceKeysProvider.future);
      final mls = await keys?.ensurePublished();
      if (!ref.mounted) return;
      if (keys == null || mls == null) {
        state = const ChatsState(loading: false);
        return;
      }
      final messaging = Messaging(
        session: keys.session,
        mls: mls,
        store: const SecureSessionStore(),
        blobs: deviceBlobs(const SecureSessionStore()),
        sendsReadReceipts: _sendsReadReceipts,
      );
      state = ChatsState(
        messaging: messaging,
        conversations: await messaging.conversations(),
        loading: false,
      );
      _timer = Timer.periodic(_sweep, (_) => refresh());
      await refresh();
      unawaited(_listen(messaging));
    } on AuthFailure catch (error) {
      if (!ref.mounted) return;
      state = ChatsState(loading: false, failure: error.reason);
      _timer = Timer(_retry, _start);
    }
  }

  Future<bool> _sendsReadReceipts() async {
    try {
      final privacy = await ref.read(accountRepositoryProvider).privacy();
      return privacy.enabled('readReceipts');
    } on AuthFailure {
      return false;
    }
  }

  /// New messages arrive as soon as they are sent: a request stays open on
  /// the server until there is something.
  Future<void> _listen(Messaging messaging) async {
    bool current() => ref.mounted && identical(state.messaging, messaging);
    while (current()) {
      var ok = false;
      try {
        if (await messaging.waitForNews()) {
          if (!current()) return;
          ok = await refresh();
        } else {
          ok = true;
        }
      } on Exception {
        // Offline, or a server that cannot wait: ask the plain way.
        if (!current()) return;
        await refresh();
      }
      await Future<void>.delayed(
        ok ? const Duration(milliseconds: 200) : _retry,
      );
    }
  }

  /// Receives what is waiting and redraws. False if it failed.
  Future<bool> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<bool> _refresh() async {
    final messaging = state.messaging;
    if (messaging == null) return false;
    AuthFailureReason? failure;
    try {
      await messaging.sync();
    } on AuthFailure catch (error) {
      failure = error.reason;
    } on Exception {
      failure = AuthFailureReason.server;
    }
    await _reload(failure);
    return failure == null;
  }

  Future<void> _reload([AuthFailureReason? failure]) async {
    final messaging = state.messaging;
    if (messaging == null) return;
    final conversations = await messaging.conversations();
    if (!ref.mounted) return;
    state = ChatsState(
      messaging: messaging,
      conversations: conversations,
      loading: false,
      failure: failure,
    );
  }

  Future<String> open(String username) async {
    final id = await state.messaging!.open(username);
    await _reload();
    return id;
  }

  /// Throws [AuthFailure] or [ChatFailure]; nothing is added then.
  Future<void> send(String chatId, String text, {String? replyTo}) async {
    try {
      await state.messaging!.send(chatId, text, replyTo: replyTo);
    } finally {
      await _reload();
    }
  }

  Future<void> sendVoice(String chatId, Voice voice, {String? replyTo}) async {
    try {
      await state.messaging!.sendVoice(chatId, voice, replyTo: replyTo);
    } finally {
      await _reload();
    }
  }

  Future<void> react(String chatId, String messageId, String emoji) =>
      _then(() => state.messaging!.react(chatId, messageId, emoji));

  Future<void> correct(String chatId, String messageId, String text) =>
      _then(() => state.messaging!.correct(chatId, messageId, text));

  Future<void> deleteForAll(String chatId, String messageId) =>
      _then(() => state.messaging!.deleteForAll(chatId, messageId));

  Future<void> _then(Future<void> Function() action) async {
    try {
      await action();
    } finally {
      await _reload();
    }
  }

  /// A change that stays on this device.
  Future<void> edit(
    String chatId,
    void Function(Conversation chat) change,
  ) async {
    await state.messaging?.edit(chatId, change);
    await _reload();
  }

  Future<void> setTimer(String chatId, int seconds) async {
    await state.messaging?.setTimer(chatId, seconds);
    await _reload();
  }

  Future<void> markRead(String chatId) async {
    await state.messaging?.markRead(chatId);
    await _reload();
  }
}

final chatsProvider = NotifierProvider<ChatsController, ChatsState>(
  ChatsController.new,
);
