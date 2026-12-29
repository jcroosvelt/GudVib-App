import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/avatar.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/presentation/chats_screen.dart';
import 'package:gudvib/features/presence/presence.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _Chats extends ChatsController {
  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      Conversation(id: 'a', username: 'nadia', displayName: 'Nadia'),
      Conversation(id: 'b', username: 'paul', displayName: 'Paul'),
      Conversation(id: 'g', isGroup: true, displayName: 'Famille'),
    ],
  );
}

class _Source implements PresenceSource {
  final asked = <({bool active, List<String> watch})>[];

  @override
  Future<Map<String, Presence>> beat({
    required bool active,
    required List<String> watch,
  }) async {
    asked.add((active: active, watch: watch));
    return {'nadia': (online: true, lastSeen: DateTime.now())};
  }
}

Widget _app(Widget home, _Source source) => ProviderScope(
  overrides: [
    chatsProvider.overrideWith(_Chats.new),
    presenceSourceProvider.overrideWithValue(source),
  ],
  child: MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  ),
);

void main() {
  testWidgets('a green dot by whoever is online, and word when leaving', (
    tester,
  ) async {
    final source = _Source();
    await tester.pumpWidget(
      _app(
        const PresenceBeat(child: Scaffold(body: ConversationList())),
        source,
      ),
    );
    await tester.pump();
    await tester.pump();
    // Groups are not asked about.
    expect(source.asked.single.watch, ['nadia', 'paul']);
    final online = [
      for (final avatar in tester.widgetList<Avatar>(find.byType(Avatar)))
        if (avatar.online) avatar.name,
    ];
    expect(online, ['Nadia']);
    expect(find.bySemanticsLabel(RegExp('@nadia, En ligne')), findsOneWidget);

    await tester.pump(presenceEvery);
    expect(source.asked, hasLength(2));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(source.asked.last.active, isFalse);
    expect(source.asked, hasLength(3));
    await tester.pump(presenceEvery * 2);
    expect(source.asked, hasLength(3));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(source.asked.last.active, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('says today, yesterday or the day', (tester) async {
    late BuildContext here;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            here = context;
            return const SizedBox();
          },
        ),
        _Source(),
      ),
    );
    final now = DateTime(2026, 12, 29, 15);
    String? said(DateTime at, {bool online = false}) =>
        presenceText(here, (online: online, lastSeen: at), now);
    expect(said(now, online: true), 'En ligne');
    expect(said(DateTime(2026, 12, 29, 9, 5)), 'Vu aujourd’hui à 09:05');
    expect(said(DateTime(2026, 12, 28, 23, 40)), 'Vu hier à 23:40');
    expect(said(DateTime(2026, 12, 20)), startsWith('Vu le '));
    expect(presenceText(here, null, now), isNull);
  });
}
