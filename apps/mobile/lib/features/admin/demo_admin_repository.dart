import 'admin_repository.dart';

/// Demo mode: invented figures, changed in memory only.
class DemoAdminRepository implements AdminRepository {
  final _users = <AdminRow>[
    _user('1', 'marie', 'Marie Joseph', reports: 0, devices: 2),
    _user('2', 'jean', 'Jean Baptiste', reports: 0, devices: 1),
    _user('3', 'spam_bot', 'Gagnez vite', reports: 4, devices: 6),
    _user('4', 'sophia', 'Sophia Pierre', reports: 0, devices: 1),
  ];

  final _announcements = <AdminRow>[
    {
      'id': 'a1',
      'title': 'Bonne année !',
      'text': 'Toute l’équipe vous souhaite de bonnes vibes pour 2027.',
      'level': 'celebration',
      'createdAt': '2026-12-28T12:00:00Z',
      'expiresAt': '2027-01-05T12:00:00Z',
    },
  ];

  final _switches = <String, Object?>{
    'signupsClosed': false,
    'channelCreationClosed': false,
    'publishingPaused': false,
  };

  static AdminRow _user(
    String id,
    String username,
    String name, {
    required int reports,
    required int devices,
  }) => {
    'id': id,
    'username': username,
    'displayName': name,
    'status': 'active',
    'createdAt': '2026-12-2${id}T10:00:00Z',
    'devices': devices,
    'lastActiveOn': '2026-12-28',
    'reports': reports,
    'admin': false,
  };

  @override
  Future<AdminRow> get(String path) async => switch (Uri.parse(path).path) {
    'me/role' => {'admin': true},
    'announcements' || 'admin/announcements' => {
      'items': [..._announcements],
    },
    'me/support' => {'items': const <Object?>[]},
    'admin/overview' => {
      'users': 1284,
      'newToday': 37,
      'newWeek': 212,
      'activeWeek': 861,
      'suspended': 3,
      'devices': 1630,
      'groups': 148,
      'channels': 26,
      'posts': 540,
      'waitingMessages': 92,
      'openReports': 2,
      'openSupport': 1,
      'databaseBytes': 48 * 1024 * 1024,
      'signups': [
        for (final (i, count) in const [
          12,
          18,
          9,
          22,
          31,
          27,
          19,
          25,
          33,
          29,
          41,
          38,
          30,
          37,
        ].indexed)
          <String, Object?>{'day': '2026-12-${15 + i}', 'count': count},
      ],
    },
    'admin/users' => {
      'items': [
        for (final user in _users)
          if ('${user['username']} ${user['displayName']}'
              .toLowerCase()
              .contains(
                (Uri.parse(path).queryParameters['q'] ?? '').toLowerCase(),
              ))
            {...user},
      ],
    },
    'admin/reports' => {
      'accounts': [
        <String, Object?>{
          'id': 'r1',
          'reason': 'spam',
          'details': 'Envoie des liens en boucle.',
          'reported': 'spam_bot',
          'reportedId': '3',
          'reportedStatus': 'active',
          'reporter': 'marie',
          'createdAt': '2026-12-28T09:00:00Z',
        },
      ],
      'channels': [
        <String, Object?>{
          'id': 'r2',
          'reason': 'abuse',
          'channel': 'Bons plans',
          'channelId': 'c2',
          'postId': 'p1',
          'postText': 'Message signalé par un lecteur.',
          'suspended': false,
          'createdAt': '2026-12-27T15:00:00Z',
        },
      ],
    },
    'admin/channels' => {
      'items': [
        <String, Object?>{
          'id': 'c1',
          'name': 'Actualités Jacmel',
          'handle': 'jacmel',
          'verified': true,
          'suspended': false,
          'subscribers': 940,
          'posts': 211,
          'reports': 0,
        },
        <String, Object?>{
          'id': 'c2',
          'name': 'Bons plans',
          'handle': 'bonsplans',
          'verified': false,
          'suspended': false,
          'subscribers': 87,
          'posts': 34,
          'reports': 1,
        },
      ],
    },
    'admin/support' => {
      'items': [
        <String, Object?>{
          'id': 's1',
          'category': 'idea',
          'request': 'Pourrait-on avoir des autocollants ?',
          'username': 'jean',
          'closed': false,
          'createdAt': '2026-12-28T08:00:00Z',
        },
      ],
    },
    'admin/settings' => {
      'switches': {..._switches},
      'versions': [
        for (final platform in const ['android', 'ios', 'web'])
          <String, Object?>{
            'platform': platform,
            'minimumVersion': '0.1.0',
            'latestVersion': '0.1.0',
          },
      ],
    },
    'admin/audit' => {
      'items': [
        <String, Object?>{
          'action': 'announcement.published',
          'at': '2026-12-28T12:00:00Z',
          'admin': 'admin',
        },
      ],
    },
    _ => <String, Object?>{},
  };

  @override
  Future<void> post(String path, [AdminRow? body]) async {
    final parts = path.split('/');
    if (path == 'admin/announcements' && body != null) {
      _announcements.insert(0, {
        ...body,
        'id': 'a${_announcements.length + 2}',
        'createdAt': DateTime.now().toIso8601String(),
        'expiresAt': DateTime.now()
            .add(Duration(days: body.number('days')))
            .toIso8601String(),
      });
    }
    if (parts.length == 4 && parts[1] == 'users') {
      for (final user in _users.where((u) => u['id'] == parts[2])) {
        if (parts[3] == 'suspend') user['status'] = 'suspended';
        if (parts[3] == 'reactivate') user['status'] = 'active';
      }
    }
  }

  @override
  Future<void> patch(String path, AdminRow body) async {
    if (path == 'admin/settings') _switches.addAll(body);
  }

  @override
  Future<void> put(String path, AdminRow body) async {}

  @override
  Future<void> delete(String path) async {
    _announcements.removeWhere((a) => path.endsWith('/${a['id']}'));
  }
}
