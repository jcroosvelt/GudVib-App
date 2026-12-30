// The demo's administration: fictitious figures, and nothing is changed.

import 'admin_repository.dart';

class DemoAdminRepository implements AdminRepository {
  @override
  Future<bool> isAdmin() async => true;

  @override
  Future<List<Announcement>> announcements() async => const [
    Announcement(
      'demo',
      'Bienvenue sur GudVib',
      'Les directs sont arrivés : lancez le vôtre depuis les statuts.',
    ),
  ];

  @override
  Future<Json> send(String method, String path, [Json? body]) async =>
      path == 'gifts' ? {'code': 'DEMO234567'} : {};

  @override
  Future<Json> read(String path, [Map<String, String>? query]) async =>
      switch (path) {
        'overview' => {
          'accounts': 1284,
          'newAccounts': 96,
          'activeToday': 412,
          'activeWeek': 903,
          'suspended': 3,
          'premium': 57,
          'revenue': 182500,
          'revenueMonth': 31500,
          'channels': 42,
          'groups': 118,
          'openReports': 2,
          'storageBytes': 3.4e9,
          'callsToday': 67,
          'livesNow': 1,
          'days': [
            for (final (i, n) in [
              4, 7, 6, 9, 12, 8, 11, 14, 10, 13, 17, 15, 19, 16, //
            ].indexed)
              {'day': '2026-12-${16 + i}', 'accounts': n},
          ],
        },
        'users' => {
          'items': [
            _user('Marie Dérilus', 'mariederilus', premium: true),
            _user('Jean Baptiste', 'jeanbaptiste', reports: 1),
            _user('Carline Joseph', 'carlinej'),
            _user('Compte signalé', 'promo509', suspended: true, reports: 4),
          ],
        },
        'reports' => {
          'items': [
            {
              'id': 'r1',
              'kind': 'account',
              'reason': 'spam',
              'details': 'M’envoie des offres tous les jours.',
              'target': '@promo509',
              'reporter': '@carlinej',
              'at': '2026-12-29T09:12:00Z',
            },
            {
              'id': 'r2',
              'kind': 'channel',
              'reason': 'illegal',
              'details': 'Gagnez 50 000 gourdes en une heure, envoyez…',
              'target': 'Bons plans PaP',
              'reporter': '@jeanbaptiste',
              'at': '2026-12-28T20:40:00Z',
            },
          ],
        },
        'channels' => {
          'items': [
            _channel('Actu Haïti', 'actuhaiti', 5210, verified: true),
            _channel('Étudiants UEH', 'etudiantsueh', 812, group: true),
            _channel('Bons plans PaP', 'bonsplanspap', 96),
          ],
        },
        'premium' => {
          'htgPerUsd': 132.5,
          'plans': [
            {
              'code': 'm1',
              'months': 1,
              'amountUsdCents': 399,
              'amountHtg': 529,
              'active': true,
            },
            {
              'code': 'm12',
              'months': 12,
              'amountUsdCents': 3900,
              'amountHtg': 5168,
              'active': true,
            },
          ],
          'gifts': [
            {
              'code': 'NOEL7K2QXM',
              'months': 1,
              'uses': 50,
              'used': 18,
              'note': 'Fêtes de fin d’année',
              'active': true,
            },
          ],
          'payments': [
            {
              'username': 'mariederilus',
              'amountHtg': 529,
              'amountUsdCents': 399,
              'months': 1,
              'method': 'moncash',
              'paid': true,
              'at': '2026-12-29T08:00:00Z',
            },
            {
              'username': 'carlinej',
              'amountHtg': 5168,
              'amountUsdCents': 3900,
              'months': 12,
              'method': 'carte',
              'paid': false,
              'at': '2026-12-28T17:30:00Z',
            },
          ],
        },
        'settings' => {
          'registrationsOpen': true,
          'livesEnabled': true,
          'meetingsEnabled': true,
          'paymentsOpen': true,
        },
        'services' => {
          'database': 'ok',
          'files': 'ok',
          'calls': 'ok',
          'notifications': 'ok',
          'payments': 'off',
        },
        'journal' => {
          'items': [
            _entry('user.suspend', '@promo509'),
            _entry('channel.verify', 'Actu Haïti'),
            _entry('gift.create', ''),
          ],
        },
        'releases' => {
          'page': 'https://github.com/jcroosvelt/GudVib-App/releases/new',
          'items': [
            {
              'id': 'r1',
              'version': '1.1.1',
              'status': 'published',
              'at': '2026-12-30T12:00:00Z',
            },
          ],
        },
        _ => {},
      };

  static Json _user(
    String name,
    String username, {
    bool premium = false,
    bool suspended = false,
    int reports = 0,
  }) => {
    'id': username,
    'displayName': name,
    'username': username,
    'suspended': suspended,
    'admin': false,
    'createdAt': '2026-12-20T10:00:00Z',
    'premiumUntil': premium ? '2027-01-29T10:00:00Z' : null,
    'devices': 1,
    'reports': reports,
  };

  static Json _channel(
    String name,
    String handle,
    int members, {
    bool group = false,
    bool verified = false,
  }) => {
    'id': handle,
    'kind': group ? 'group' : 'channel',
    'name': name,
    'handle': handle,
    'members': members,
    'verified': verified,
    'suspended': false,
  };

  static Json _entry(String action, String target) => {
    'admin': '@alexdemo',
    'action': action,
    'target': target,
    'at': '2026-12-29T10:30:00Z',
  };
}
