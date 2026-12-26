/// Fictitious content, shown only when the app is built with
/// `--dart-define=GUDVIB_DEMO=true`. Nothing here comes from or goes to a
/// server; a strip at the bottom of every screen says so.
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
    this.read = false,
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

  /// Our last message has been read.
  final bool read;
}

class DemoContact {
  const DemoContact(this.id, this.name, this.username);

  final String id;
  final String name;
  final String username;
}

class DemoCall {
  const DemoCall(this.name, this.detail, {this.video = false});

  final String name;
  final String detail;
  final bool video;
}

abstract final class Demo {
  static const myName = 'Alex Démo';
  static const myUsername = '@alexdemo';
  static const myBio = 'Compte de démonstration';

  /// Drawn placeholder pictures, by display name.
  static const photos = {
    myName: 'me',
    'Marie': 'marie',
    'Marie Dérilus': 'marie',
    'Jean': 'jean',
    'Jean Baptiste': 'jean',
    'Sophia': 'sophia',
    'Sophia Joseph': 'sophia',
    'Richard': 'david',
    'Richard Louis': 'david',
    'David Pierre': 'david',
    'La Famille': 'famille',
    'Amis de la plage': 'jacmel',
    'Groupe Études': 'etudes',
    'Business & Projets': 'business',
  };

  static String? photo(String name) {
    final file = photos[name];
    return file == null ? null : 'assets/demo/$file.jpg';
  }

  /// Shown with an unseen status.
  static const statusNames = ['Marie', 'Jean', 'Sophia', 'Richard'];

  static const contacts = [
    DemoContact('david', 'David Pierre', 'davidp'),
    DemoContact('jean', 'Jean Baptiste', 'jeanb'),
    DemoContact('marie', 'Marie Dérilus', 'marie'),
    DemoContact('richard', 'Richard Louis', 'rich'),
    DemoContact('sophia', 'Sophia Joseph', 'sophia.j'),
  ];

  static const chats = [
    DemoChat(
      'marie',
      'Marie Dérilus',
      'Ok, à tout à l’heure !',
      '14:32',
      unread: 2,
      online: true,
    ),
    // Shown with the group icon, as in the mock-up.
    DemoChat(
      'famille',
      'La Famille',
      'Papa : Bonne journée à tous 😊',
      '13:50',
      unread: 1,
      group: true,
      members: 128,
      pinned: true,
    ),
    DemoChat(
      'jacmel',
      'Amis de la plage',
      'Super ! 👌',
      '12:18',
      group: true,
      members: 74,
    ),
    DemoChat('david', 'David Pierre', 'Merci bro !', '11:45', read: true),
    DemoChat(
      'etudes',
      'Groupe Études',
      'Vous : On se voit demain ?',
      'Hier',
      group: true,
      members: 56,
    ),
  ];

  /// Groups tab: the badge is the unread count shown in the mock-up.
  static const groups = [
    DemoChat(
      'famille',
      'La Famille',
      '',
      '',
      group: true,
      members: 128,
      pinned: true,
    ),
    DemoChat(
      'jacmel',
      'Amis de la plage',
      '',
      '',
      group: true,
      members: 74,
      unread: 3,
    ),
    DemoChat('etudes', 'Groupe Études', '', '', group: true, members: 56),
    DemoChat(
      'business',
      'Business & Projets',
      '',
      '',
      group: true,
      members: 32,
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
