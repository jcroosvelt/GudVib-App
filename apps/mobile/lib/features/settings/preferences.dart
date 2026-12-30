import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/data/session_store.dart';
import 'data/media_rules.dart';

const _key = 'gudvib.preferences';

/// Sizes of message text, relative to the normal one.
const messageScales = [0.9, 1.0, 1.15, 1.3, 1.5];

/// Text colours of received messages; all readable on their light bubble.
/// Null follows the theme.
const messageColors = <Color?>[
  null,
  Color(0xFF000000),
  Color(0xFF0A2A8A),
  Color(0xFF0B5D3B),
  Color(0xFF5B1A78),
];

enum StatusAudience { contacts, except, only, nobody }

/// Choices about this device only.
class Preferences {
  const Preferences({
    this.themeMode = ThemeMode.system,
    this.messageScale = 1.0,
    this.messageColor = 0,
    this.chatTheme = 0,
    this.wallpaper = '',
    this.chatWallpapers = const {},
    this.enterSends = true,
    this.linkPreviews = true,
    this.toneChats = 1,
    this.toneGroups = 1,
    this.vibrateGroups = true,
    this.ringtone = 1,
    this.vibrateCalls = true,
    this.reminders = false,
    this.ephemeral = 0,
    this.autoMobile = mobileDownloads,
    this.autoWifi = wifiDownloads,
    this.autoRoaming = roamingDownloads,
    this.saveChats = galleryKeeps,
    this.saveGroups = galleryKeeps,
    this.saveChannels = galleryKeeps,
    this.streamVideos = true,
    this.callSaver = CallSaver.roaming,
    this.bubbleStyle = 0,
    this.accent = 0,
    this.proxy = '',
    this.appIcon = 'Default',
    this.chatCapture = true,
    this.statusCapture = true,
    this.reduceMotion = false,
    this.boldText = false,
    this.groupReadReceipts = true,
    this.groupTyping = true,
    this.keepVoiceDays = 0,
    this.statusAudience = StatusAudience.contacts,
    this.statusPeople = const [],
    this.statusMuted = const [],
    this.notifyChats = true,
    this.notifyGroups = true,
    this.notifyPreview = true,
    this.notifyVibrate = true,
    this.mutedChats = const [],
  });

  final ThemeMode themeMode;
  final double messageScale;
  final int messageColor;

  /// Colour of my bubbles in conversations without one of their own.
  final int chatTheme;

  /// '' is white, 'auto' follows the mode, else 'dark', 'photo' or a colour.
  final String wallpaper;

  /// Conversations that chose their own.
  final Map<String, String> chatWallpapers;
  final bool enterSends;

  /// Whether the other side may capture my chats and statuses on screen.
  final bool chatCapture;
  final bool statusCapture;

  /// Sound of a new message (0 is silent), in chats and in groups.
  final int toneChats;
  final int toneGroups;
  final bool vibrateGroups;

  /// Sound of an incoming call, 0 is silent.
  final int ringtone;
  final bool vibrateCalls;

  /// Say again, a little later, that something waits to be read.
  final bool reminders;

  /// Seconds my messages last in a conversation with no timer of its own.
  final int ephemeral;

  /// What is downloaded without asking, on each kind of network.
  final MediaRules autoMobile;
  final MediaRules autoWifi;
  final MediaRules autoRoaming;

  /// What that arrives also goes to the phone's gallery.
  final MediaRules saveChats;
  final MediaRules saveGroups;
  final MediaRules saveChannels;

  /// Play a video while it downloads.
  final bool streamVideos;
  final CallSaver callSaver;

  /// The automatic download rules of [network], null without one.
  MediaRules? downloadsOn(NetworkKind network) => switch (network) {
    NetworkKind.wifi => autoWifi,
    NetworkKind.mobile => autoMobile,
    NetworkKind.roaming => autoRoaming,
    NetworkKind.none => null,
  };
  final int bubbleStyle;

  /// Main colour of the application, 0 is GudVib's blue.
  final int accent;

  /// `host:port` every request goes through, or empty.
  final String proxy;

  /// One of the aliases of the Android manifest.
  final String appIcon;

  /// Fetch what a link leads to before sending it.
  final bool linkPreviews;
  final bool reduceMotion;
  final bool boldText;

  /// Within what the account already shares: groups can be told less.
  final bool groupReadReceipts;
  final bool groupTyping;

  /// Days the sound of a voice note stays on this device, 0 for always.
  final int keepVoiceDays;

  /// Which contacts get my statuses, with [statusPeople] as their
  /// conversations when some are excepted or chosen.
  final StatusAudience statusAudience;
  final List<String> statusPeople;

  /// Accounts and groups whose statuses are set aside.
  final List<String> statusMuted;

  /// Alerts shown while the app is open: nothing can arrive once it is closed.
  final bool notifyChats;
  final bool notifyGroups;
  final bool notifyPreview;
  final bool notifyVibrate;

  /// Conversations that never alert.
  final List<String> mutedChats;

  Preferences copyWith({
    ThemeMode? themeMode,
    double? messageScale,
    int? messageColor,
    int? chatTheme,
    String? wallpaper,
    Map<String, String>? chatWallpapers,
    bool? enterSends,
    bool? linkPreviews,
    int? toneChats,
    int? toneGroups,
    bool? vibrateGroups,
    int? ringtone,
    bool? vibrateCalls,
    bool? reminders,
    int? ephemeral,
    MediaRules? autoMobile,
    MediaRules? autoWifi,
    MediaRules? autoRoaming,
    MediaRules? saveChats,
    MediaRules? saveGroups,
    MediaRules? saveChannels,
    bool? streamVideos,
    CallSaver? callSaver,
    int? bubbleStyle,
    int? accent,
    String? proxy,
    String? appIcon,
    bool? chatCapture,
    bool? statusCapture,
    bool? reduceMotion,
    bool? boldText,
    bool? groupReadReceipts,
    bool? groupTyping,
    int? keepVoiceDays,
    StatusAudience? statusAudience,
    List<String>? statusPeople,
    List<String>? statusMuted,
    bool? notifyChats,
    bool? notifyGroups,
    bool? notifyPreview,
    bool? notifyVibrate,
    List<String>? mutedChats,
  }) => Preferences(
    themeMode: themeMode ?? this.themeMode,
    messageScale: messageScale ?? this.messageScale,
    messageColor: messageColor ?? this.messageColor,
    chatTheme: chatTheme ?? this.chatTheme,
    wallpaper: wallpaper ?? this.wallpaper,
    chatWallpapers: chatWallpapers ?? this.chatWallpapers,
    enterSends: enterSends ?? this.enterSends,
    linkPreviews: linkPreviews ?? this.linkPreviews,
    toneChats: toneChats ?? this.toneChats,
    toneGroups: toneGroups ?? this.toneGroups,
    vibrateGroups: vibrateGroups ?? this.vibrateGroups,
    ringtone: ringtone ?? this.ringtone,
    vibrateCalls: vibrateCalls ?? this.vibrateCalls,
    reminders: reminders ?? this.reminders,
    ephemeral: ephemeral ?? this.ephemeral,
    autoMobile: autoMobile ?? this.autoMobile,
    autoWifi: autoWifi ?? this.autoWifi,
    autoRoaming: autoRoaming ?? this.autoRoaming,
    saveChats: saveChats ?? this.saveChats,
    saveGroups: saveGroups ?? this.saveGroups,
    saveChannels: saveChannels ?? this.saveChannels,
    streamVideos: streamVideos ?? this.streamVideos,
    callSaver: callSaver ?? this.callSaver,
    bubbleStyle: bubbleStyle ?? this.bubbleStyle,
    accent: accent ?? this.accent,
    proxy: proxy ?? this.proxy,
    appIcon: appIcon ?? this.appIcon,
    chatCapture: chatCapture ?? this.chatCapture,
    statusCapture: statusCapture ?? this.statusCapture,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    boldText: boldText ?? this.boldText,
    groupReadReceipts: groupReadReceipts ?? this.groupReadReceipts,
    groupTyping: groupTyping ?? this.groupTyping,
    keepVoiceDays: keepVoiceDays ?? this.keepVoiceDays,
    statusAudience: statusAudience ?? this.statusAudience,
    statusPeople: statusPeople ?? this.statusPeople,
    statusMuted: statusMuted ?? this.statusMuted,
    notifyChats: notifyChats ?? this.notifyChats,
    notifyGroups: notifyGroups ?? this.notifyGroups,
    notifyPreview: notifyPreview ?? this.notifyPreview,
    notifyVibrate: notifyVibrate ?? this.notifyVibrate,
    mutedChats: mutedChats ?? this.mutedChats,
  );

  Map<String, Object> toJson() => {
    'themeMode': themeMode.name,
    'messageScale': messageScale,
    'messageColor': messageColor,
    'chatTheme': chatTheme,
    'wallpaper': wallpaper,
    'chatWallpapers': chatWallpapers,
    'enterSends': enterSends,
    'linkPreviews': linkPreviews,
    'toneChats': toneChats,
    'toneGroups': toneGroups,
    'vibrateGroups': vibrateGroups,
    'ringtone': ringtone,
    'vibrateCalls': vibrateCalls,
    'reminders': reminders,
    'ephemeral': ephemeral,
    'autoMobile': autoMobile.toJson(),
    'autoWifi': autoWifi.toJson(),
    'autoRoaming': autoRoaming.toJson(),
    'saveChats': saveChats.toJson(),
    'saveGroups': saveGroups.toJson(),
    'saveChannels': saveChannels.toJson(),
    'streamVideos': streamVideos,
    'callSaver': callSaver.name,
    'bubbleStyle': bubbleStyle,
    'accent': accent,
    'proxy': proxy,
    'appIcon': appIcon,
    'chatCapture': chatCapture,
    'statusCapture': statusCapture,
    'reduceMotion': reduceMotion,
    'boldText': boldText,
    'groupReadReceipts': groupReadReceipts,
    'groupTyping': groupTyping,
    'keepVoiceDays': keepVoiceDays,
    'statusAudience': statusAudience.name,
    'statusPeople': statusPeople,
    'statusMuted': statusMuted,
    'notifyChats': notifyChats,
    'notifyGroups': notifyGroups,
    'notifyPreview': notifyPreview,
    'notifyVibrate': notifyVibrate,
    'mutedChats': mutedChats,
  };

  /// The single "show in the gallery" switch of earlier versions.
  static MediaRules _gallery(Map<String, Object?> json, String key) =>
      MediaRules.fromJson(
        json[key],
        json['galleryMedia'] == false
            ? galleryKeeps.copyWith(on: false)
            : galleryKeeps,
      );

  factory Preferences.fromJson(Map<String, Object?> json) => Preferences(
    themeMode:
        ThemeMode.values.asNameMap()[json['themeMode']] ?? ThemeMode.system,
    messageScale: (json['messageScale'] as num?)?.toDouble() ?? 1.0,
    messageColor: json['messageColor'] as int? ?? 0,
    chatTheme: json['chatTheme'] as int? ?? 0,
    wallpaper: json['wallpaper'] as String? ?? '',
    chatWallpapers:
        (json['chatWallpapers'] as Map?)?.cast<String, String>() ?? const {},
    enterSends: json['enterSends'] != false,
    linkPreviews: json['linkPreviews'] != false,
    toneChats: json['toneChats'] as int? ?? 1,
    toneGroups: json['toneGroups'] as int? ?? 1,
    vibrateGroups: json['vibrateGroups'] != false,
    ringtone: json['ringtone'] as int? ?? 1,
    vibrateCalls: json['vibrateCalls'] != false,
    reminders: json['reminders'] == true,
    ephemeral: json['ephemeral'] as int? ?? 0,
    autoMobile: MediaRules.fromJson(json['autoMobile'], mobileDownloads),
    autoWifi: MediaRules.fromJson(json['autoWifi'], wifiDownloads),
    autoRoaming: MediaRules.fromJson(json['autoRoaming'], roamingDownloads),
    saveChats: _gallery(json, 'saveChats'),
    saveGroups: _gallery(json, 'saveGroups'),
    saveChannels: _gallery(json, 'saveChannels'),
    streamVideos: json['streamVideos'] != false,
    callSaver:
        CallSaver.values.asNameMap()[json['callSaver']] ?? CallSaver.roaming,
    bubbleStyle: json['bubbleStyle'] as int? ?? 0,
    accent: json['accent'] as int? ?? 0,
    proxy: json['proxy'] as String? ?? '',
    appIcon: json['appIcon'] as String? ?? 'Default',
    chatCapture: json['chatCapture'] != false,
    statusCapture: json['statusCapture'] != false,
    reduceMotion: json['reduceMotion'] == true,
    boldText: json['boldText'] == true,
    groupReadReceipts: json['groupReadReceipts'] != false,
    groupTyping: json['groupTyping'] != false,
    keepVoiceDays: json['keepVoiceDays'] as int? ?? 0,
    statusAudience:
        StatusAudience.values.asNameMap()[json['statusAudience']] ??
        StatusAudience.contacts,
    statusPeople:
        (json['statusPeople'] as List?)?.cast<String>().toList() ?? const [],
    statusMuted:
        (json['statusMuted'] as List?)?.cast<String>().toList() ?? const [],
    notifyChats: json['notifyChats'] != false,
    notifyGroups: json['notifyGroups'] != false,
    notifyPreview: json['notifyPreview'] != false,
    notifyVibrate: json['notifyVibrate'] != false,
    mutedChats:
        (json['mutedChats'] as List?)?.cast<String>().toList() ?? const [],
  );
}

/// What was chosen on this device, or null if nothing can be read.
Future<Preferences?> savedPreferences(SessionStore store) async {
  try {
    final raw = await store.read(_key);
    return raw == null
        ? null
        : Preferences.fromJson(jsonDecode(raw) as Map<String, Object?>);
  } on Exception {
    // No storage here (tests): the defaults stay.
    return null;
  }
}

class PreferencesController extends Notifier<Preferences> {
  final _store = const SecureSessionStore();

  @override
  Preferences build() {
    _restore();
    return const Preferences();
  }

  Future<void> _restore() async {
    final saved = await savedPreferences(_store);
    if (saved != null && ref.mounted) state = saved;
  }

  Future<void> change(Preferences next) async {
    state = next;
    try {
      await _store.write(_key, jsonEncode(next.toJson()));
    } on Exception {
      // The choice then lasts until the app closes.
    }
  }
}

final preferencesProvider =
    NotifierProvider<PreferencesController, Preferences>(
      PreferencesController.new,
    );
