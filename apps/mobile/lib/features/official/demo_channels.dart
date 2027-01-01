// The demo's official accounts: fictitious, and nothing is sent.

import 'dart:async';

import '../channels/channels_repository.dart';

Map<String, Object?> _channel(String kind, String text, int unread) => {
  'id': 'official-$kind',
  'kind': 'channel',
  'official': kind,
  'name': kind == 'ads' ? 'Annonces' : 'Équipe GudVib',
  'verified': true,
  'reactionsEnabled': false,
  'role': 'admin',
  'subscribers': 1284,
  'unread': unread,
  'lastText': text,
  'lastAt': '2026-12-29T${kind == 'ads' ? '11:00' : '13:40'}:00Z',
};

Map<String, Object?> _post(String id, String text, String at) => {
  'id': id,
  'text': text,
  'publishAt': at,
  'views': 912,
  'reactions': [
    {'emoji': '❤️', 'count': 48},
    {'emoji': '👍', 'count': 17},
  ],
};

const _team =
    'Nouveau : les directs sont là. Lancez le vôtre depuis l’onglet Statuts.';
const _ad = 'Boulangerie Lakay : −20 % sur les commandes de samedi.';

/// Only what the demo's screens ask for.
class DemoChannelsRepository implements ChannelsRepository {
  @override
  Future<List<Channel>> mine() async => [
    Channel.fromJson(_channel('team', _team, 1)),
    Channel.fromJson(_channel('ads', _ad, 0)),
  ];

  @override
  Future<Channel> read(String id) async =>
      (await mine()).firstWhere((c) => c.id == id);

  @override
  Future<(List<ChannelPost>, bool)> posts(
    String id, [
    DateTime? before,
  ]) async => (
    [
      if (id.endsWith('ads'))
        ChannelPost.fromJson(_post('a1', _ad, '2026-12-29T11:00:00Z'))
      else ...[
        ChannelPost.fromJson(_post('t2', _team, '2026-12-29T13:40:00Z')),
        ChannelPost.fromJson(
          _post(
            't1',
            'Bienvenue sur GudVib. Vos discussions sont chiffrées de bout '
                'en bout : personne d’autre ne peut les lire.',
            '2026-12-28T09:00:00Z',
          ),
        ),
      ],
    ],
    false,
  );

  @override
  Future<List<OfficialStatus>> statuses() async => [
    OfficialStatus.fromJson({
      'id': 's1',
      'official': 'team',
      'text': 'Les directs sont arrivés 🎉',
      'style': {'background': 1},
      'publishAt': '2026-12-29T13:40:00Z',
      'until': '2026-12-30T13:40:00Z',
      'views': 640,
    }),
    OfficialStatus.fromJson({
      'id': 's2',
      'official': 'ads',
      'text': 'Boulangerie Lakay\nSamedi : −20 %',
      'style': {'background': 3},
      'publishAt': '2026-12-29T11:00:00Z',
      'until': '2027-01-01T11:00:00Z',
      'views': 388,
    }),
  ];

  @override
  Future<void> seeStatus(String id) async {}

  @override
  Future<List<Channel>> discover(
    String query, {
    bool? group,
    bool adult = false,
  }) async => const [];

  /// The demo keeps nothing between two openings.
  @override
  Future<(Channel, List<ChannelPost>, bool)?> peek(String id) async => null;

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Démo : rien n’est envoyé.');
}
