// Turns what a push announced into words a person can read, once the phone has
// received and deciphered what it was about; and does what was asked from a
// notification (answer, mark as read, refuse a call).
import 'dart:typed_data';
import 'dart:ui';

import '../account/account_repository.dart';
import '../auth/data/session_store.dart';
import '../calls/data/calls_repository.dart';
import '../channels/channels_repository.dart';
import '../chats/data/chat_models.dart';
import '../chats/data/messaging.dart';
import '../settings/preferences.dart';
import 'data/notice_queue.dart';
import 'data/phone_notices.dart';

/// One account of the phone, with what may be asked of it.
class NoticeAccount {
  const NoticeAccount({
    required this.slot,
    required this.messaging,
    this.account,
    this.channels,
    this.calls,
  });

  final int slot;
  final Messaging messaging;
  final AccountRepository? account;
  final ChannelsRepository? channels;
  final CallsRepository? calls;
}

/// A line of a conversation as a notification says it.
String noticeLine(ChatMessage message) {
  if (message.text.trim().isNotEmpty) return message.text.trim();
  return message.media == null ? '' : '📎 ${message.media!.name}';
}

/// What to show for [data] about the conversation [chat]; null when there is
/// nothing left to tell (it was read meanwhile).
Notice? chatNotice(
  Conversation chat,
  Map<String, Object?> data,
  Preferences prefs,
  int slot,
) {
  final kind = data['kind']! as String;
  final neutral = data['body'] as String? ?? '';
  final channel = data['channel'] as String? ?? 'messages';
  // A locked conversation gives nothing away, not even its name.
  final name = chat.locked
      ? 'GudVib'
      : chat.isGroup
      ? chat.name
      : chat.displayName;
  NoticeTarget target(String? call) =>
      (slot: slot, about: chat.id, chat: chat.id, call: call);

  if (kind == 'call') {
    return Notice(
      id: noticeId('call:${chat.id}'),
      title: name,
      body: neutral,
      channel: channel,
      buttons: NoticeButtons.call,
      target: target(data['call'] as String?),
    );
  }
  if (kind == 'message' || kind == 'mention') {
    final theirs = [
      for (final message in chat.messages)
        if (!message.mine && message.call == null) message,
    ];
    final waiting = chat.unread < theirs.length ? chat.unread : theirs.length;
    if (waiting <= 0) return null;
    final shown = theirs.sublist(theirs.length - (waiting > 6 ? 6 : waiting));
    final open = !chat.locked && prefs.notifyPreview;
    final lines = [
      for (final message in shown)
        if (noticeLine(message) case final line when line.isNotEmpty)
          chat.isGroup
              ? '${chat.members[message.from]?.displayName ?? ''} : $line'
              : line,
    ];
    return Notice(
      id: noticeId('chat:${chat.id}'),
      title: kind == 'mention' && !chat.locked ? '@ $name' : name,
      body: open && lines.isNotEmpty ? lines.join('\n') : neutral,
      channel: channel,
      buttons: chat.locked ? NoticeButtons.none : NoticeButtons.chat,
      count: chat.unread,
      target: target(null),
    );
  }
  // A reaction, a pin, a status, a missed call: who, and what kind of thing.
  return Notice(
    id: noticeId(kind == 'missed' ? 'call:${chat.id}' : '$kind:${chat.id}'),
    title: name,
    body: neutral,
    channel: channel,
    target: target(null),
  );
}

/// The neutral words of the server, when nothing more can be read.
Notice plainNotice(Map<String, Object?> data, {int slot = 0}) {
  final kind = data['kind'] as String? ?? 'message';
  final chat = data['chat'] as String? ?? '';
  return Notice(
    id: noticeId(
      kind == 'call' || kind == 'missed'
          ? 'call:$chat'
          : kind == 'message' || kind == 'mention'
          ? 'chat:$chat'
          : '$kind:$chat',
    ),
    title: 'GudVib',
    body: data['body'] as String? ?? '',
    channel: data['channel'] as String? ?? 'messages',
    target: (slot: slot, about: _about(kind, chat), chat: null, call: null),
  );
}

/// What opening the application from a notification of [kind] leads to.
String _about(String kind, String chat) => switch (kind) {
  'live' || 'status' || 'shared' => 'live',
  'joined' => 'joined',
  'request' || 'accepted' => 'request',
  'official' => 'official:$chat',
  'channel' || 'reply' => 'channel:$chat',
  'mention' when chat.isNotEmpty => 'channel:$chat',
  _ => chat,
};

const _ofChannels = {'official', 'channel', 'reply', 'mention'};

/// Whose notification it is, at a glance. A locked conversation shows
/// nothing, and a picture that does not come in time is done without.
Future<Uint8List?> noticePhoto(
  AccountRepository? account,
  Conversation chat,
) async {
  if (chat.locked) return null;
  if (chat.isGroup) return chat.photoBytes;
  try {
    return await account
        ?.avatar(chat.username)
        .timeout(const Duration(seconds: 8));
  } on Exception {
    return null;
  }
}

/// Null when [data] is not about this account.
Future<(Notice?,)?> _compose(
  NoticeAccount on,
  Map<String, Object?> data,
  Preferences prefs,
  List<Conversation> chats,
) async {
  final kind = data['kind'] as String? ?? '';
  final about = data['chat'] as String? ?? '';
  final chat = chats.where((c) => c.id == about).firstOrNull;
  if (chat != null) {
    final notice = chatNotice(chat, data, prefs, on.slot);
    if (notice == null) return (null,);
    return (notice.withPhoto(await noticePhoto(on.account, chat)),);
  }

  final plain = plainNotice(data, slot: on.slot);
  Notice named(String title, String body) => Notice(
    id: plain.id,
    title: title,
    body: body,
    channel: plain.channel,
    target: plain.target,
  );
  try {
    if (_ofChannels.contains(kind) && about.isNotEmpty) {
      final place = (await on.channels?.mine())
          ?.where((c) => c.id == about)
          .firstOrNull;
      if (place == null) return null;
      // What is public, or written by GudVib itself, may be read out.
      final last = kind == 'channel' || kind == 'official';
      return (
        named(
          place.name,
          last && prefs.notifyPreview
              ? place.lastText ?? plain.body
              : plain.body,
        ),
      );
    }
    if (kind == 'request' || kind == 'accepted') {
      final account = on.account;
      final people = kind == 'request'
          ? await account?.requests()
          : account is RemoteAccountRepository
          ? await account.accepted()
          : null;
      if (people == null || people.isEmpty) return null;
      return (named(people.first.displayName, plain.body),);
    }
  } on Exception {
    return (plain,);
  }
  // Nothing of this account's: a live, or a new contact of the phone book.
  return about.isEmpty ? (plain,) : null;
}

/// Deals with what waits for [on]; what concerns another account stays.
/// [ring] is false when the open application already plays the ringtone.
Future<void> settleNotices(
  NoticeAccount on,
  SessionStore store,
  Preferences prefs,
  Locale locale, {
  bool ring = true,
}) async {
  final items = await takeNotices(store);
  if (items.isEmpty) return;
  final left = <NoticeItem>[];
  for (final item in items) {
    try {
      if (item['act'] case final String act) {
        if (item['slot'] != on.slot) {
          left.add(item);
          continue;
        }
        final chat = item['chat'] as String? ?? '';
        if (act == actionDecline) {
          final call = item['call'] as String?;
          if (call != null) await on.calls?.decline(call);
          await phoneNotices.cancel(id: noticeId('call:$chat'));
        } else {
          final text = (item['text'] as String? ?? '').trim();
          if (act == actionReply && text.isNotEmpty) {
            await on.messaging.send(chat, text);
          }
          await on.messaging.markRead(chat);
          await phoneNotices.cancel(id: noticeId('chat:$chat'));
        }
        continue;
      }
      final made = await _compose(
        on,
        item,
        prefs,
        await on.messaging.conversations(),
      );
      if (made == null) {
        left.add(item);
      } else if (made.$1 case final notice?) {
        if (item['kind'] == 'missed') await phoneNotices.cancel(id: notice.id);
        await showNotice(
          notice,
          locale,
          ring: ring,
          quiet: item['shown'] == true,
        );
      } else if (item['shown'] == true) {
        // Read elsewhere meanwhile.
        await phoneNotices.cancel(id: plainNotice(item).id);
      }
    } on Exception {
      // Tried again with the next delivery.
      left.add({...item, 'tries': (item['tries'] as int? ?? 0) + 1});
    }
  }
  await keepNotices(store, [
    for (final item in left)
      if ((item['tries'] as int? ?? 0) < 3) item,
  ]);
}

/// What no account of the phone claimed is said in the server's words.
Future<void> showLeftNotices(SessionStore store, Locale locale) async {
  for (final item in await takeNotices(store)) {
    if (item['act'] != null) continue;
    await showNotice(plainNotice(item), locale, quiet: item['shown'] == true);
  }
}
