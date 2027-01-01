// The phone's side of the notifications sent while the application is closed.
// What is shown is written by the server, in neutral words: nothing is decrypted
// for it.
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../delivery/delivery.dart';

abstract interface class PushPhone {
  /// Asks the person, once. False if notifications are refused.
  Future<bool> allow();

  /// The address of this installation (its Firebase identifier), for the
  /// server. Null if Firebase did not give it.
  Future<String?> address();

  Stream<String> get renewed;

  /// What the notification that started the application is about: a
  /// conversation, or [pushLive].
  Future<String?> openedWith();

  /// The same for the notifications touched while it runs.
  Stream<String> get opened;

  /// What the server announces while the application is on screen.
  Stream<Map<String, Object?>> get arrived;
}

class FirebasePhone implements PushPhone {
  FirebasePhone._(this._messaging) {
    _messaging.onRegistered.listen((identifier) {
      if (identifier == _address) return;
      _address = identifier;
      _renewed.add(identifier);
    });
  }

  final FirebaseMessaging _messaging;
  final _renewed = StreamController<String>.broadcast();
  String? _address;

  /// Null where there is no Firebase: the web, a build without its file.
  static Future<PushPhone?> open() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      await Firebase.initializeApp();
      // Also runs while the application is closed: the messages come in.
      FirebaseMessaging.onBackgroundMessage(deliverOnPush);
      return FirebasePhone._(FirebaseMessaging.instance);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> allow() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  @override
  Future<String?> address() async {
    if (_address case final known?) return known;
    final given = Completer<String?>();
    final waiting = _messaging.onRegistered.listen((identifier) {
      if (!given.isCompleted) given.complete(identifier);
    });
    try {
      await _messaging.register();
      return await given.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => null,
      );
    } finally {
      await waiting.cancel();
    }
  }

  @override
  Stream<String> get renewed => _renewed.stream;

  @override
  Future<String?> openedWith() async =>
      _about(await _messaging.getInitialMessage());

  @override
  Stream<Map<String, Object?>> get arrived =>
      FirebaseMessaging.onMessage.map((m) => <String, Object?>{...m.data});

  @override
  Stream<String> get opened => FirebaseMessaging.onMessageOpenedApp
      .map(_about)
      .where((c) => c != null)
      .cast();

  static String? _about(RemoteMessage? message) =>
      switch ((message?.data['kind'], message?.data['chat'])) {
        (pushLive, _) => pushLive,
        (pushRequest, _) => pushRequest,
        // My status was shared again: listed with the statuses, like lives.
        (pushShared, _) => pushLive,
        (pushOfficial, final String chat) => '$pushOfficial:$chat',
        (pushChannel, final String chat) => '$pushChannel:$chat',
        // Listed with the statuses, like lives.
        (pushStatus, _) => pushLive,
        (pushJoined, _) => pushJoined,
        (_, final String chat) => chat,
        _ => null,
      };
}

/// A publication of a channel or a public group.
const pushChannel = 'channel';

/// A new status of a contact.
const pushStatus = 'status';

/// A number of the phone book has joined.
const pushJoined = 'joined';

/// Someone asks to connect: listed with the conversations.
const pushRequest = 'request';

/// The kind of the notice that a status of mine was shared again.
const pushShared = 'shared';

/// A notification about a live broadcast: they are listed with the statuses.
const pushLive = 'live';

/// The team wrote to everyone; the conversation is that of a channel.
const pushOfficial = 'official';

final pushPhoneProvider = FutureProvider<PushPhone?>(
  (ref) => FirebasePhone.open(),
);

/// True while the server may notify this phone.
class PushActive extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool active) => state = active;
}

final pushActiveProvider = NotifierProvider<PushActive, bool>(PushActive.new);
