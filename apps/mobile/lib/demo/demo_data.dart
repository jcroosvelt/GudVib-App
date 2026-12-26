/// Fictitious content, shown only when the app is built with
/// `--dart-define=GUDVIB_DEMO=true`. Nothing here comes from or goes to a
/// server; each screen says so with a banner.
library;

enum MessageKind { text, photo, voice }

class DemoMessage {
  const DemoMessage(
    this.text,
    this.time, {
    this.mine = false,
    this.kind = MessageKind.text,
  });

  final String text;
  final String time;
  final bool mine;
  final MessageKind kind;
}

class DemoChat {
  const DemoChat(
    this.id,
    this.name,
    this.preview,
    this.time, {
    this.unread = 0,
    this.group = false,
    this.members = 0,
    this.pinned = false,
    this.online = false,
  });

  final String id;
  final String name;
  final String preview;
  final String time;
  final int unread;
  final bool group;
  final int members;
  final bool pinned;
  final bool online;
}

class DemoCall {
  const DemoCall(this.name, this.when, {this.video = false});

  final String name;
  final String when;
  final bool video;
}

abstract final class Demo {
  static const myName = 'Alex Démo';
  static const myUsername = '@alexdemo';
  static const myBio = 'Journaliste • Entrepreneur • Passionné de technologie';

  static const contacts = ['Marie', 'Jean', 'Sophia', 'Richard'];

  static const chats = [
    DemoChat(
      'marie',
      'Marie Dérilus',
      'Ok, à tout à l’heure !',
      '14:32',
      unread: 2,
      online: true,
    ),
    DemoChat(
      'famille',
      'La Famille',
      'Papa : Bonne journée à tous 😊',
      '13:50',
      unread: 1,
      group: true,
      members: 12,
      pinned: true,
    ),
    DemoChat(
      'jacmel',
      'Amis de Jacmel',
      'Super ! 👌',
      '12:18',
      group: true,
      members: 74,
    ),
    DemoChat('david', 'David Pierre', 'Merci bro !', '11:45'),
    DemoChat(
      'etudes',
      'Groupe Études',
      'Vous : On se voit demain ?',
      'Hier',
      group: true,
      members: 56,
    ),
  ];

  static const messages = [
    DemoMessage('Salut ! Comment ça va ?', '14:20'),
    DemoMessage('Très bien, et toi ? 😊', '14:21', mine: true),
    DemoMessage('Ça va super !\nOn se voit aujourd’hui ?', '14:22'),
    DemoMessage('Oui, vers 5h ?', '14:23', mine: true),
    DemoMessage('Photo', '14:25', mine: true, kind: MessageKind.photo),
    DemoMessage('0:12', '14:27', mine: true, kind: MessageKind.voice),
    DemoMessage('Parfait 👍', '14:28'),
  ];

  static const calls = [
    DemoCall('Marie Dérilus', 'Appel vidéo • 16:20', video: true),
    DemoCall('David Pierre', 'Appel vocal • Hier'),
    DemoCall('Groupe Études', 'Appel vocal • Samedi'),
  ];
}
