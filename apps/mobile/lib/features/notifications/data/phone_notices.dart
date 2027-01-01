// The notifications the phone writes itself: name, words and buttons.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../l10n/app_localizations.dart';

/// What its buttons offer.
enum NoticeButtons { none, chat, call }

/// What a touch on a notification says, carried by it.
typedef NoticeTarget = ({int slot, String about, String? chat, String? call});

class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.target,
    this.channel = 'messages',
    this.buttons = NoticeButtons.none,
    this.count,
    this.photo,
  });

  final int id;
  final String title;
  final String body;
  final NoticeTarget target;

  /// The Android channel: it holds the sound the person chose.
  final String channel;
  final NoticeButtons buttons;
  final int? count;

  /// The face, or the picture of the group, shown beside the name.
  final Uint8List? photo;

  Notice withPhoto(Uint8List? photo) => Notice(
    id: id,
    title: title,
    body: body,
    target: target,
    channel: channel,
    buttons: buttons,
    count: count,
    photo: photo,
  );
}

const actionReply = 'reply';
const actionRead = 'read';
const actionDecline = 'decline';
const actionAnswer = 'answer';

/// The same number for the same thing in every part of the application, so
/// that a newer notification takes the place of the older one.
int noticeId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
  }
  return hash;
}

String noticePayload(NoticeTarget target) => jsonEncode({
  'slot': target.slot,
  'about': target.about,
  'chat': ?target.chat,
  'call': ?target.call,
});

NoticeTarget? noticeTarget(String? payload) {
  if (payload == null) return null;
  try {
    final json = jsonDecode(payload) as Map<String, Object?>;
    return (
      slot: json['slot']! as int,
      about: json['about']! as String,
      chat: json['chat'] as String?,
      call: json['call'] as String?,
    );
  } catch (_) {
    return null;
  }
}

final phoneNotices = FlutterLocalNotificationsPlugin();

const noticeSettings = InitializationSettings(
  android: AndroidInitializationSettings('ic_notification'),
);

/// Everything but calls, under one card.
const _group = 'gudvib.messages';
final _summary = noticeId('gudvib.summary');

/// The card that holds them together, once there are several, as the phone
/// shows the messages of a conversation application.
Future<void> _gather(AppLocalizations? l10n) async {
  try {
    final shown = [
      for (final n in await phoneNotices.getActiveNotifications())
        if (n.groupKey?.endsWith(_group) == true && n.id != _summary) n,
    ];
    if (shown.isEmpty) {
      await phoneNotices.cancel(id: _summary);
      return;
    }
    if (l10n == null || shown.length < 2) return;
    final said = l10n.noticeSummary(shown.length);
    await phoneNotices.show(
      id: _summary,
      title: 'GudVib',
      body: said,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'messages',
          'Messages',
          groupKey: _group,
          setAsGroupSummary: true,
          groupAlertBehavior: GroupAlertBehavior.children,
          onlyAlertOnce: true,
          styleInformation: InboxStyleInformation([
            for (final n in shown.take(7))
              '${n.title ?? ''}  ${(n.body ?? '').split('\n').last}',
          ], summaryText: said),
        ),
      ),
    );
  } catch (_) {
    // The phone then gathers them in its own way.
  }
}

/// Takes away what warned of what is now on screen. A notification leaves
/// only when swiped away, touched, or its subject opened.
Future<void> clearNotices(String about, List<String> kinds) async {
  for (final kind in kinds) {
    try {
      await phoneNotices.cancel(id: noticeId('$kind:$about'));
    } catch (_) {
      // Where the phone writes no notification, there is none to take away.
    }
  }
  await _gather(null);
}

/// Rings until the notification goes (Android's FLAG_INSISTENT).
const _insistent = 4;

Future<void> showNotice(
  Notice notice,
  Locale locale, {
  bool ring = true,
  bool quiet = false,
}) async {
  final l10n = lookupAppLocalizations(
    AppLocalizations.supportedLocales.any(
          (l) => l.languageCode == locale.languageCode,
        )
        ? Locale(locale.languageCode)
        : const Locale('fr'),
  );
  final call = notice.buttons == NoticeButtons.call;
  final actions = switch (notice.buttons) {
    NoticeButtons.none => <AndroidNotificationAction>[],
    NoticeButtons.chat => [
      AndroidNotificationAction(
        actionReply,
        l10n.reply,
        inputs: [AndroidNotificationActionInput(label: l10n.reply)],
        cancelNotification: false,
      ),
      AndroidNotificationAction(actionRead, l10n.noticeMarkRead),
    ],
    NoticeButtons.call => [
      AndroidNotificationAction(actionDecline, l10n.noticeDecline),
      AndroidNotificationAction(
        actionAnswer,
        l10n.noticeAnswer,
        showsUserInterface: true,
      ),
    ],
  };
  await phoneNotices.show(
    id: notice.id,
    title: notice.title,
    body: notice.body,
    payload: noticePayload(notice.target),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        notice.channel,
        notice.channel.startsWith('calls') ? l10n.tabCalls : 'Messages',
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(notice.body),
        actions: actions,
        number: notice.count,
        groupKey: call ? null : _group,
        // Completing what was just said makes no second sound.
        onlyAlertOnce: quiet,
        largeIcon: notice.photo == null
            ? null
            : ByteArrayAndroidBitmap(notice.photo!),
        category: call
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message,
        fullScreenIntent: call,
        ongoing: call,
        timeoutAfter: call ? 60000 : null,
        additionalFlags: call && ring ? Int32List.fromList([_insistent]) : null,
      ),
    ),
  );
  if (!call) await _gather(l10n);
}
