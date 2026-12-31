// What the phone itself knows: the numbers of its phone book and where it is.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _maxThumb = 150000;

/// A point on Earth.
class Place {
  const Place(this.latitude, this.longitude, {this.thumb});

  final double latitude;
  final double longitude;

  /// A small picture of the map around, sent with the point.
  final String? thumb;

  Uint8List? get picture {
    final data = thumb;
    if (data == null) return null;
    try {
      return base64.decode(data);
    } on FormatException {
      return null;
    }
  }

  /// Null when the content is not a point.
  static Place? fromJson(Object? json) {
    if (json case {'lat': final num lat, 'lng': final num lng}
        when lat.abs() <= 90 && lng.abs() <= 180) {
      final thumb = (json as Map)['thumb'];
      return Place(
        lat.toDouble(),
        lng.toDouble(),
        thumb: thumb is String && thumb.length <= _maxThumb ? thumb : null,
      );
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'thumb': ?thumb,
  };

  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// Opens in the maps application of the phone, or in a browser.
  Uri get map => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$latitude,$longitude',
  });
}

/// The answer to "where am I": a place, or why there is none.
sealed class Fix {
  const Fix();
}

class Found extends Fix {
  const Found(this.place);
  final Place place;
}

/// The permission was refused.
class Refused extends Fix {
  const Refused();
}

/// The location of the phone is switched off.
class SwitchedOff extends Fix {
  const SwitchedOff();
}

class NoFix extends Fix {
  const NoFix();
}

abstract interface class DevicePeople {
  /// Numbers of the phone book with their country code, null when the
  /// permission is refused. With [ask] false, never shows the question.
  Future<List<String>?> phonebook({bool ask = true});

  /// With [ask] false, never shows the question: refused without it.
  Future<Fix> position({required bool precise, bool ask = true});
}

class AndroidPeople implements DevicePeople {
  static const _channel = MethodChannel('gudvib/nearby');

  @override
  Future<List<String>?> phonebook({bool ask = true}) async {
    try {
      final found = await _channel.invokeListMethod<Object?>('contacts', {
        'ask': ask,
      });
      return found?.whereType<String>().toList();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<Fix> position({required bool precise, bool ask = true}) async {
    final Map<String, Object?>? answer;
    try {
      answer = await _channel.invokeMapMethod<String, Object?>('position', {
        'precise': precise,
        'ask': ask,
      });
    } on PlatformException {
      return const NoFix();
    } on MissingPluginException {
      return const NoFix();
    }
    if (answer == null) return const Refused();
    if (answer['off'] == true) return const SwitchedOff();
    final place = Place.fromJson(answer);
    return place == null ? const NoFix() : Found(place);
  }
}

/// Null on a computer or a browser, which have neither.
final devicePeopleProvider = Provider<DevicePeople?>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? AndroidPeople()
      : null,
);
