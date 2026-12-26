import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/data/session_store.dart';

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
    this.enterSends = true,
    this.reduceMotion = false,
    this.boldText = false,
    this.groupReadReceipts = true,
    this.groupTyping = true,
    this.keepVoiceDays = 0,
    this.statusAudience = StatusAudience.contacts,
    this.statusPeople = const [],
    this.statusMuted = const [],
  });

  final ThemeMode themeMode;
  final double messageScale;
  final int messageColor;

  /// Colour of my bubbles in conversations without one of their own.
  final int chatTheme;
  final bool enterSends;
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

  Preferences copyWith({
    ThemeMode? themeMode,
    double? messageScale,
    int? messageColor,
    int? chatTheme,
    bool? enterSends,
    bool? reduceMotion,
    bool? boldText,
    bool? groupReadReceipts,
    bool? groupTyping,
    int? keepVoiceDays,
    StatusAudience? statusAudience,
    List<String>? statusPeople,
    List<String>? statusMuted,
  }) => Preferences(
    themeMode: themeMode ?? this.themeMode,
    messageScale: messageScale ?? this.messageScale,
    messageColor: messageColor ?? this.messageColor,
    chatTheme: chatTheme ?? this.chatTheme,
    enterSends: enterSends ?? this.enterSends,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    boldText: boldText ?? this.boldText,
    groupReadReceipts: groupReadReceipts ?? this.groupReadReceipts,
    groupTyping: groupTyping ?? this.groupTyping,
    keepVoiceDays: keepVoiceDays ?? this.keepVoiceDays,
    statusAudience: statusAudience ?? this.statusAudience,
    statusPeople: statusPeople ?? this.statusPeople,
    statusMuted: statusMuted ?? this.statusMuted,
  );

  Map<String, Object> toJson() => {
    'themeMode': themeMode.name,
    'messageScale': messageScale,
    'messageColor': messageColor,
    'chatTheme': chatTheme,
    'enterSends': enterSends,
    'reduceMotion': reduceMotion,
    'boldText': boldText,
    'groupReadReceipts': groupReadReceipts,
    'groupTyping': groupTyping,
    'keepVoiceDays': keepVoiceDays,
    'statusAudience': statusAudience.name,
    'statusPeople': statusPeople,
    'statusMuted': statusMuted,
  };

  factory Preferences.fromJson(Map<String, Object?> json) => Preferences(
    themeMode:
        ThemeMode.values.asNameMap()[json['themeMode']] ?? ThemeMode.system,
    messageScale: (json['messageScale'] as num?)?.toDouble() ?? 1.0,
    messageColor: json['messageColor'] as int? ?? 0,
    chatTheme: json['chatTheme'] as int? ?? 0,
    enterSends: json['enterSends'] != false,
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
  );
}

class PreferencesController extends Notifier<Preferences> {
  final _store = const SecureSessionStore();

  @override
  Preferences build() {
    _restore();
    return const Preferences();
  }

  Future<void> _restore() async {
    try {
      final raw = await _store.read(_key);
      if (raw != null && ref.mounted) {
        state = Preferences.fromJson(jsonDecode(raw) as Map<String, Object?>);
      }
    } on Exception {
      // No storage here (tests): the defaults stay.
    }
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
