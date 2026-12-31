// A time capsule as the conversation knows it. Its content waits, sealed, on
// the server, which hands it out only from the date on; the key travels in the
// encrypted message and the server never has it.

class Capsule {
  Capsule({
    required this.id,
    required this.key,
    required this.size,
    required this.at,
    this.opened = false,
    this.gone = false,
    this.text = '',
  });

  /// Its name on the server.
  final String id;

  /// Opens what the server holds.
  final String key;

  /// Bytes of the content in clear.
  final int size;

  /// From when it may be opened.
  final DateTime at;

  bool opened;

  /// Taken back, or no longer to be had.
  bool gone;

  /// What it said, once opened.
  String text;

  bool get due => !DateTime.now().isBefore(at);

  /// What lists and quotes show, and versions that do not know capsules.
  static const label = '⏳ Capsule';

  /// What travels in the message.
  Map<String, Object?> definition() => {
    'id': id,
    'key': key,
    'size': size,
    'at': at.toUtc().toIso8601String(),
  };

  static final _id = RegExp(r'^[0-9a-f-]{36}$');

  /// As received: not yet opened, whatever it says.
  static Capsule? received(Object? json) {
    if (json
        case {
          'id': final String id,
          'key': final String key,
          'size': final int size,
          'at': final String at,
        }
        when _id.hasMatch(id) && size > 0 && size <= maxCapsuleBytes) {
      final date = DateTime.tryParse(at);
      if (date == null) return null;
      return Capsule(id: id, key: key, size: size, at: date.toLocal());
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    ...definition(),
    if (opened) 'opened': true,
    if (gone) 'gone': true,
    if (text.isNotEmpty) 'text': text,
  };

  static Capsule? fromJson(Object? json) {
    final capsule = received(json);
    if (capsule == null) return null;
    final kept = json! as Map;
    return capsule
      ..opened = kept['opened'] == true
      ..gone = kept['gone'] == true
      ..text = kept['text'] as String? ?? '';
  }
}

/// The content in clear: words and what describes a file, not the file.
const maxCapsuleBytes = 60000;
const maxCapsuleText = 4000;
