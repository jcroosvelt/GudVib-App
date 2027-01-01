import 'dart:ui';

import '../channels/channels_repository.dart';
import '../notifications/notices.dart';
import '../settings/language.dart';
import '../auth/data/account_slots.dart';
import '../auth/data/session_store.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contacts/presentation/my_contacts_screen.dart' show contactsProvider;
import '../contacts/requests.dart';
import '../account/account_repository.dart';
import '../account/avatars.dart';
import '../auth/auth_controller.dart';
import '../browser/link_preview.dart';
import '../people/data/device_people.dart';
import '../premium/premium.dart';
import '../scheduled/scheduled.dart';
import '../scheduled/scheduled.dart' as schedules show handScheduled;
import '../scheduled/scheduled_files.dart';
import '../keys/device_keys.dart';
import '../auth/data/auth_repository.dart';
import '../settings/preferences.dart';
import '../backup/data/backup_service.dart';
import 'data/living_card.dart';
import 'data/chat_models.dart';
import '../calls/data/calls_repository.dart';
import '../media/data/media_models.dart';
import '../lives/data/live_invite.dart';
import 'data/messaging.dart';
import 'data/messaging_setup.dart';
import '../delivery/delivery.dart';
import '../delivery/gate_web.dart'
    if (dart.library.io) '../delivery/gate_io.dart';
import '../stories/data/status_models.dart';

/// Pause after a failure.
const _retry = Duration(seconds: 4);

/// Looked at anyway, to erase what has disappeared.
const _sweep = Duration(seconds: 30);

/// Writing is signalled this often, and shown a little longer.
const _typingEvery = Duration(seconds: 3);
const _typingShown = Duration(seconds: 6);

/// [keysLost] is repaired by registering the device anew.
enum EncryptionProblem { engine, keysLost, other }

class ChatsState {
  const ChatsState({
    this.messaging,
    this.conversations = const [],
    this.loading = true,
    this.failure,
    this.typing = const {},
    this.statuses = const [],
    this.lives = const [],
    this.problem,
  });

  /// Broadcasts announced to me that may still be on air.
  final List<LiveInvite> lives;

  /// Why this device cannot encrypt, when it is not the network.
  final EncryptionProblem? problem;

  /// Statuses of the last day, mine included, oldest first.
  final List<StatusPost> statuses;

  /// Ids of the conversations where the other side is writing.
  final Set<String> typing;

  /// Null while loading, and if this device cannot encrypt.
  final Messaging? messaging;
  final List<Conversation> conversations;
  final bool loading;
  final AuthFailureReason? failure;

  Conversation? byId(String id) =>
      conversations.where((c) => c.id == id).firstOrNull;
}

/// Who receives a status, among the direct conversations.
List<String> statusTargetsOf(
  List<Conversation> conversations,
  Preferences prefs,
) {
  final chosen = prefs.statusPeople.toSet();
  // Someone chosen before the first message is kept by pseudo.
  bool picked(Conversation chat) =>
      chosen.contains(chat.id) || chosen.contains(chat.username);
  return [
    for (final chat in conversations)
      if (!chat.isGroup &&
          switch (prefs.statusAudience) {
            StatusAudience.contacts => chat.isContact,
            StatusAudience.except => chat.isContact && !picked(chat),
            StatusAudience.only => picked(chat),
            StatusAudience.nobody => false,
          })
        chat.id,
  ];
}

class ChatsController extends Notifier<ChatsState> {
  Timer? _timer;
  Timer? _again;
  Future<bool>? _refreshing;

  /// False while the keys of this device still have to reach the server.
  var _published = true;

  /// Who is writing, and when to stop showing it.
  final _typing = <String, Timer>{};
  final _signalled = <String, DateTime>{};

  /// The setting, asked at most once a minute.
  bool? _tellsTyping;
  DateTime? _askedTyping;

  @override
  ChatsState build() {
    // A new sign-in starts over.
    ref.watch(authProvider.select((state) => state is SignedIn));
    // Another account has another repository, and other conversations.
    ref.watch(authRepositoryProvider);
    ref.onDispose(_stop);
    _stop();
    if (ref.read(authProvider) is! SignedIn) {
      return const ChatsState(loading: false);
    }
    _start();
    return const ChatsState();
  }

  void _stop() {
    deliverFromApp = null;
    _timer?.cancel();
    _again?.cancel();
    for (final timer in _typing.values) {
      timer.cancel();
    }
    _typing.clear();
    _signalled.clear();
    _askedTyping = null;
  }

  /// Called while something is being written in a conversation.
  Future<void> writing(String chatId) async {
    final messaging = state.messaging;
    final now = DateTime.now();
    final last = _signalled[chatId];
    if (messaging == null ||
        (last != null && now.difference(last) < _typingEvery)) {
      return;
    }
    final group = state.byId(chatId)?.isGroup ?? false;
    if (group && !ref.read(preferencesProvider).groupTyping) return;
    _signalled[chatId] = now;
    try {
      final asked = _askedTyping;
      if (asked == null || now.difference(asked) > const Duration(minutes: 1)) {
        final privacy = await ref.read(accountRepositoryProvider).privacy();
        _tellsTyping = privacy.enabled('typingIndicator');
        _askedTyping = now;
      }
      if (_tellsTyping ?? false) await messaging.sendTyping(chatId);
    } on Exception {
      // Only a hint: the message itself is what matters.
    }
  }

  void _show(String chatId, {required bool writing}) {
    _typing.remove(chatId)?.cancel();
    if (writing) {
      _typing[chatId] = Timer(
        _typingShown,
        () => _show(chatId, writing: false),
      );
    }
    if (!ref.mounted) return;
    state = ChatsState(
      messaging: state.messaging,
      conversations: state.conversations,
      loading: false,
      failure: state.failure,
      typing: _typing.keys.toSet(),
      statuses: state.statuses,
      lives: state.lives,
    );
  }

  Future<void> _start() async {
    try {
      final keys = await ref.read(deviceKeysProvider.future);
      // What is already here is shown without waiting for the server.
      final kept = await keys?.local();
      final mls = kept ?? await keys?.ensurePublished();
      if (!ref.mounted) return;
      if (keys == null || mls == null) {
        state = const ChatsState(
          loading: false,
          problem: EncryptionProblem.engine,
        );
        return;
      }
      final messaging = messagingFor(
        keys: keys,
        mls: mls,
        preferences: () => ref.read(preferencesProvider),
        sendsReadReceipts: _sendsReadReceipts,
      );
      messaging.onHeld = () {
        unawaited(ref.read(deliveryProvider)());
        // Shown at once, with its clock.
        unawaited(_reload(state.failure));
      };
      // A call that came while the application was closed.
      for (final call in await takeKeptRinging(messaging.store, mls.identity)) {
        ref.read(incomingCallProvider.notifier).ring(call);
      }
      // The job run while closed hands over to the application when it is here.
      deliverFromApp = () async {
        if (!ref.mounted) return false;
        final done = await refresh();
        await _notices(messaging);
        return done && !await messaging.hasWaiting();
      };
      state = ChatsState(
        messaging: messaging,
        conversations: await messaging.conversations(),
        statuses: await messaging.statuses(),
        lives: await messaging.lives(),
        loading: false,
      );
      _timer = Timer.periodic(_sweep, (_) => refresh());
      _published = kept == null;
      await refresh();
      unawaited(_listen(messaging));
      unawaited(_backUp(messaging));
    } on AuthFailure catch (error) {
      if (!ref.mounted) return;
      state = ChatsState(loading: false, failure: error.reason);
      _timer = Timer(_retry, _start);
    } on DeviceKeysLost {
      if (!ref.mounted) return;
      state = const ChatsState(
        loading: false,
        problem: EncryptionProblem.keysLost,
      );
    } catch (_) {
      // Nothing is logged: it may concern key material. Say so and let the
      // person try again instead of waiting for ever.
      if (!ref.mounted) return;
      state = const ChatsState(
        loading: false,
        problem: EncryptionProblem.other,
      );
    }
  }

  /// Tries to start encryption again.
  Future<void> restart() async {
    _timer?.cancel();
    state = const ChatsState();
    await _start();
  }

  /// The daily copy, when the person has turned it on.
  Future<void> _backUp(Messaging messaging) async {
    try {
      await backupsFor(messaging, messaging.store).backupIfDue();
    } on Exception {
      // The backup screen says when the last copy was made.
    }
  }

  /// The application is open but out of sight: it writes the notifications.
  Future<void> _notices(Messaging messaging) async {
    const store = SecureSessionStore();
    await settleNotices(
      NoticeAccount(
        slot: await activeSlot(store),
        messaging: messaging,
        account: ref.read(accountRepositoryProvider),
        channels: ref.read(channelsRepositoryProvider),
        calls: ref.read(callsRepositoryProvider),
      ),
      store,
      ref.read(preferencesProvider),
      ref.read(languageProvider) ?? PlatformDispatcher.instance.locale,
      ring: false,
    );
    await showLeftNotices(
      store,
      ref.read(languageProvider) ?? PlatformDispatcher.instance.locale,
    );
    // What was answered or marked as read shows at once.
    await _reload(state.failure);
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
        // Without a network, only the sync tells when it is back.
        if (state.failure != null) {
          ok = await refresh();
          await Future<void>.delayed(
            ok ? const Duration(milliseconds: 200) : _retry,
          );
          continue;
        }
        final asked = DateTime.now();
        final news = await messaging.waitForNews();
        if (!current()) return;
        for (final chatId in news.typing) {
          _show(chatId, writing: true);
        }
        // A connection asked or accepted is signalled the same way.
        if (news.changed.isNotEmpty) {
          ref
            ..invalidate(requestsProvider)
            ..invalidate(contactsProvider);
        }
        for (final chatId in news.changed) {
          await loadInvitations();
          if (state.byId(chatId)?.isGroup ?? false) await refreshGroup(chatId);
        }
        if (news.waiting) {
          ok = await refresh();
        } else {
          // An empty answer at once means the server did not wait.
          ok =
              news.typing.isNotEmpty ||
              news.changed.isNotEmpty ||
              DateTime.now().difference(asked) > const Duration(seconds: 1);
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

  /// Gives the server what was scheduled and it does not have yet. False if
  /// some still waits for the network.
  Future<bool> handScheduled() async {
    final messaging = state.messaging;
    if (messaging == null) return true;
    try {
      final result =
          await ScheduledStore(
            ref.read(accountStoreProvider),
            ref.read(scheduledFilesProvider),
            messaging.userId,
          ).hand(
            (item, bytes) => schedules.handScheduled(
              item,
              bytes,
              messaging: messaging,
              channels: ref.read(channelsRepositoryProvider),
              preferences: ref.read(preferencesProvider),
            ),
          );
      if (result.changed && ref.mounted) ref.invalidate(scheduledProvider);
      return result.done;
    } on Exception {
      // The next round tries again.
      return false;
    }
  }

  Future<bool> _refresh() async {
    final messaging = state.messaging;
    if (messaging == null) return false;
    AuthFailureReason? failure;
    // What waits to leave is tried even when receiving failed: on a weak
    // network one may work and not the other.
    for (final step in [messaging.sync, messaging.flush]) {
      try {
        await step();
      } on AuthFailure catch (error) {
        failure ??= error.reason;
      } on Exception {
        failure ??= AuthFailureReason.server;
      }
    }
    if (ref.mounted) await handScheduled();
    // Looked for again soon, even while a request for news is still open.
    _again?.cancel();
    if (failure != null && ref.mounted) _again = Timer(_retry, refresh);
    final back = failure == null && state.failure != null;
    await _reload(failure);
    if (back) {
      ref.invalidate(avatarProvider);
      ref.invalidate(premiumProvider);
    }
    if (failure == null && !_published) unawaited(_publishLater());
    // Files come in behind: nothing waits for them.
    unawaited(
      messaging
          .fetchFiles()
          .then((came) => came && ref.mounted ? _reload(failure) : null)
          .catchError((Object _) {}),
    );
    return failure == null;
  }

  /// The server is told this device's keys once it can be reached.
  Future<void> _publishLater() async {
    _published = true;
    try {
      await (await ref.read(deviceKeysProvider.future))?.ensurePublished();
    } on Exception {
      _published = false;
    }
  }

  Future<void> _reload([AuthFailureReason? failure]) async {
    final messaging = state.messaging;
    if (messaging == null) return;
    for (final call in messaging.takeRinging()) {
      ref.read(incomingCallProvider.notifier).ring(call);
    }
    final conversations = await messaging.conversations();
    final statuses = await messaging.statuses();
    final lives = await messaging.lives();
    if (!ref.mounted) return;
    // A message from someone ends their "writing".
    for (final chat in conversations) {
      final before = state.byId(chat.id)?.messages.length ?? 0;
      if (chat.messages.length > before && !chat.messages.last.mine) {
        _typing.remove(chat.id)?.cancel();
      }
    }
    state = ChatsState(
      typing: _typing.keys.toSet(),
      messaging: messaging,
      conversations: conversations,
      statuses: statuses,
      lives: lives,
      loading: false,
      failure: failure,
    );
  }

  Future<String> open(String username) async {
    final id = await state.messaging!.open(username);
    await _reload(state.failure);
    return id;
  }

  Future<LinkPreview?> _preview(String text) async =>
      ref.read(preferencesProvider).linkPreviews ? previewFor(text) : null;

  /// Throws [AuthFailure] or [ChatFailure]; nothing is added then.
  Future<void> send(
    String chatId,
    String text, {
    String? replyTo,
    String? messageId,
    bool forwarded = false,
  }) async {
    await _leaves(
      () async => state.messaging!.send(
        chatId,
        text,
        forwarded: forwarded,
        replyTo: replyTo,
        preview: await _preview(text),
        messageId: messageId,
      ),
    );
  }

  /// Sends, or keeps for later: a kept message is tried again at once, which
  /// also tells whether the network is there.
  Future<void> _leaves(Future<bool> Function() send) async {
    var waits = false;
    try {
      waits = await send();
    } finally {
      await _reload(state.failure);
    }
    if (waits) unawaited(refresh());
  }

  Future<void> sendVoice(
    String chatId,
    Voice voice, {
    String? replyTo,
    String? messageId,
    bool forwarded = false,
  }) async {
    await _leaves(
      () => state.messaging!.sendVoice(
        chatId,
        voice,
        forwarded: forwarded,
        replyTo: replyTo,
        messageId: messageId,
      ),
    );
  }

  Future<void> sendPlace(
    String chatId,
    Place place, {
    String? replyTo,
    bool forwarded = false,
  }) async {
    await _leaves(
      () => state.messaging!.sendPlace(
        chatId,
        place,
        replyTo: replyTo,
        forwarded: forwarded,
      ),
    );
  }

  Future<void> sendCard(
    String chatId,
    LivingCard card, {
    String? replyTo,
    bool forwarded = false,
  }) async {
    await _leaves(
      () => state.messaging!.sendCard(
        chatId,
        card,
        replyTo: replyTo,
        forwarded: forwarded,
      ),
    );
  }

  Future<void> vote(String chatId, String messageId, List<int> choices) =>
      _then(() => state.messaging!.vote(chatId, messageId, choices));

  Future<void> tick(String chatId, String messageId, int item, bool done) =>
      _then(() => state.messaging!.tick(chatId, messageId, item, done));

  Future<void> closeCard(String chatId, String messageId) =>
      _then(() => state.messaging!.closeCard(chatId, messageId));

  Future<void> sendCapsule(
    String chatId,
    DateTime at, {
    String text = '',
    MediaDraft? draft,
  }) async {
    await _leaves(
      () => state.messaging!.sendCapsule(chatId, at, text: text, draft: draft),
    );
  }

  Future<void> openCapsule(String chatId, String messageId) =>
      _then(() => state.messaging!.openCapsule(chatId, messageId));

  Future<void> cancelCapsule(String chatId, String messageId) =>
      _then(() => state.messaging!.cancelCapsule(chatId, messageId));

  Future<void> sendCall(
    String chatId,
    String callId,
    String key, {
    required bool video,
  }) async {
    try {
      await state.messaging!.sendCall(chatId, callId, key, video: video);
    } finally {
      await _reload(state.failure);
    }
  }

  Future<void> sendMedia(
    String chatId,
    MediaDraft draft, {
    String caption = '',
    String? replyTo,
    String? messageId,
    bool forwarded = false,
  }) async {
    await _leaves(
      () => state.messaging!.sendMedia(
        chatId,
        draft,
        forwarded: forwarded,
        caption: caption,
        replyTo: replyTo,
        messageId: messageId,
      ),
    );
  }

  /// Sends what [message] of [from] holds to another conversation. False when
  /// its sound or its file is no longer there.
  Future<bool> forward(String from, ChatMessage message, String to) async {
    final messaging = state.messaging!;
    if (message.voiceSeconds != null) {
      final voice = await messaging.voice(message);
      if (voice == null) return false;
      await sendVoice(to, voice, forwarded: true);
    } else if (message.media case final media?) {
      final bytes = await messaging.mediaBytes(media);
      if (bytes == null) return false;
      // Sent anew, with a key of its own.
      await sendMedia(
        to,
        MediaDraft(
          bytes: bytes,
          mime: media.mime,
          width: media.width,
          height: media.height,
          seconds: media.seconds,
          thumb: media.thumbBytes,
          name: media.name,
        ),
        caption: message.text == media.label ? '' : message.text,
        forwarded: true,
      );
    } else if (message.capsule != null) {
      // Sealed for this conversation only.
      return false;
    } else if (message.card case final card?) {
      // A fresh one: the votes stay where they were cast.
      await sendCard(
        to,
        LivingCard.received(card.definition())!,
        forwarded: true,
      );
    } else if (message.place case final place?) {
      await sendPlace(to, place, forwarded: true);
    } else {
      await send(to, message.text, forwarded: true);
    }
    return true;
  }

  Future<void> removeMedia(String chatId) =>
      _then(() => state.messaging!.removeMedia(chatId));

  Future<void> react(String chatId, String messageId, String emoji) =>
      _then(() => state.messaging!.react(chatId, messageId, emoji));

  Future<void> pin(String chatId, String messageId, bool on) =>
      _then(() async => state.messaging?.pin(chatId, messageId, on));

  Future<void> correct(String chatId, String messageId, String text) =>
      _then(() => state.messaging!.correct(chatId, messageId, text));

  Future<void> deleteForAll(String chatId, String messageId) =>
      _then(() => state.messaging!.deleteForAll(chatId, messageId));

  Future<void> _then(Future<void> Function() action) async {
    try {
      await action();
    } finally {
      await _reload(state.failure);
    }
  }

  Future<String> createGroup(
    String name,
    List<String> usernames, {
    String photo = '',
    bool anonymous = false,
  }) async {
    try {
      return await state.messaging!.createGroup(
        name,
        usernames,
        photo: photo,
        anonymous: anonymous,
      );
    } finally {
      await _reload(state.failure);
    }
  }

  Future<void> setAnonymous(String chatId, bool anonymous) =>
      _then(() => state.messaging!.setAnonymous(chatId, anonymous));

  Future<void> editGroup(
    String chatId, {
    String? name,
    String? photo,
    String? description,
  }) => _then(
    () => state.messaging!.editGroup(
      chatId,
      name: name,
      photo: photo,
      description: description,
    ),
  );

  Future<void> setGroupSettings(
    String chatId, {
    required bool membersCanSend,
    required bool membersCanAdd,
  }) => _then(
    () => state.messaging!.setGroupSettings(
      chatId,
      membersCanSend: membersCanSend,
      membersCanAdd: membersCanAdd,
    ),
  );

  Future<void> addMember(String chatId, String username) =>
      _then(() => state.messaging!.addMember(chatId, username));

  Future<void> removeMember(String chatId, String username) =>
      _then(() => state.messaging!.removeMember(chatId, username));

  Future<void> setRole(String chatId, String username, String role) =>
      _then(() => state.messaging!.setRole(chatId, username, role));

  /// My contacts who get my statuses, as their conversations.
  List<String> statusTargets() =>
      statusTargetsOf(state.conversations, ref.read(preferencesProvider));

  /// Returns how many conversations it reached, or -1 while it waits for the
  /// network.
  Future<int> publishStatus({
    String text = '',
    int background = 0,
    int font = 0,
    String effect = 'none',
    String motion = 'none',
    Voice? voice,
    MediaDraft? media,
    bool downloadable = false,
    int days = 1,
    String? group,
  }) async {
    try {
      final result = await state.messaging!.publishStatus(
        days: days,
        preview: media == null && voice == null ? await _preview(text) : null,
        text: text,
        background: background,
        font: font,
        effect: effect,
        motion: motion,
        voice: voice,
        media: media,
        downloadable: downloadable,
        group: group,
        chatIds: group == null ? statusTargets() : const [],
      );
      if (result.post.waiting) {
        unawaited(refresh());
        return -1;
      }
      return result.reached;
    } finally {
      await _reload(state.failure);
    }
  }

  Future<void> deleteStatus(String id) =>
      _then(() => state.messaging!.deleteStatus(id));

  Future<void> tellShared(StatusPost post) =>
      _then(() => state.messaging!.tellShared(post));

  Future<void> seeStatus(StatusPost post, {bool? liked}) =>
      _then(() => state.messaging!.seeStatus(post, liked: liked));

  /// Answers privately to whoever published [post].
  Future<void> replyToStatus(StatusPost post, String text) async {
    // Answering an anonymous owner in private would name them.
    if (state.byId(post.group ?? '')?.hides(post.author) ?? false) {
      throw AuthFailure(AuthFailureReason.server, 403);
    }
    var chat = state.conversations
        .where((c) => !c.isGroup && c.peerId == post.author)
        .firstOrNull
        ?.id;
    if (chat == null) {
      final member = state.byId(post.group ?? '')?.members[post.author];
      if (member == null) throw AuthFailure(AuthFailureReason.server, 404);
      chat = await open(member.username);
    }
    final to = chat;
    await _leaves(() => state.messaging!.send(to, text, about: post));
  }

  Future<void> removeVoices(String chatId) =>
      _then(() => state.messaging!.removeVoices(chatId));

  Future<void> leaveGroup(String chatId) =>
      _then(() => state.messaging!.leaveGroup(chatId));

  Future<void> refreshGroup(String chatId) =>
      _then(() async => state.messaging?.refreshGroup(chatId));

  Future<void> loadInvitations() async {
    try {
      final found = await state.messaging?.invitations();
      if (found != null && ref.mounted) {
        ref.read(invitationsProvider.notifier).show(found);
      }
    } on Exception {
      // Asked again the next time the tab is opened.
    }
  }

  Future<void> answerInvitation(String id, {required bool accept}) async {
    final messaging = state.messaging!;
    try {
      await _then(
        () => accept
            ? messaging.acceptInvitation(id)
            : messaging.declineInvitation(id),
      );
    } finally {
      await loadInvitations();
    }
  }

  /// A change that stays on this device.
  Future<void> edit(
    String chatId,
    void Function(Conversation chat) change,
  ) async {
    await state.messaging?.edit(chatId, change);
    await _reload(state.failure);
  }

  Future<void> rename(String chatId, String name) async {
    await state.messaging?.rename(chatId, name);
    await _reload(state.failure);
  }

  Future<void> setTimer(String chatId, int seconds) async {
    await state.messaging?.setTimer(chatId, seconds);
    await _reload(state.failure);
  }

  Future<void> markRead(String chatId) async {
    await state.messaging?.markRead(
      chatId,
      seen: () => unawaited(_reload(state.failure)),
    );
    await _reload(state.failure);
  }
}

final chatsProvider = NotifierProvider<ChatsController, ChatsState>(
  ChatsController.new,
);

/// Invitations to groups that have not been answered.
final invitationsProvider =
    NotifierProvider<InvitationsController, List<Invitation>>(
      InvitationsController.new,
    );

class InvitationsController extends Notifier<List<Invitation>> {
  @override
  List<Invitation> build() {
    // Another account, or another device identity, has its own.
    ref.watch(chatsProvider.select((s) => s.messaging));
    return const [];
  }

  void show(List<Invitation> invitations) => state = invitations;
}
