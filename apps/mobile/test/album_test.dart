import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/presentation/conversation_screen.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/media/presentation/media_views.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

MediaRef _video(int number, String? album) => MediaRef(
  id: '00000000-0000-0000-0000-00000000000$number',
  key: 'k',
  mime: 'video/mp4',
  size: 1024 * 1024,
  width: 640,
  height: 360,
  seconds: 5,
  album: album,
);

void main() {
  test('what was sent together is gathered, and only that', () {
    ChatMessage message(String id, String? album, {bool mine = true}) =>
        ChatMessage(
          id: id,
          text: '',
          media: _video(1, album),
          sentAt: DateTime(2026),
          mine: mine,
        );
    final rows = albums([
      message('a', 'x'),
      message('b', 'x'),
      message('c', 'x', mine: false),
      message('d', null),
      message('e', null),
    ]);
    expect([for (final row in rows) row.length], [2, 1, 1, 1]);
    // The mark travels with the message.
    final sent = {..._video(2, 'x').toJson(), 'key': '${'A' * 43}='};
    expect(MediaRef.fromJson(sent)?.album, 'x');
  });

  testWidgets('one button brings in the whole album', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AlbumContent([
              for (var i = 1; i <= 3; i++)
                (
                  media: _video(i, 'x'),
                  load: () async {
                    loads++;
                    return Uint8List(1);
                  },
                  held: () async => false,
                  source: null,
                  onLongPress: () {},
                ),
            ]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.download), findsOneWidget);
    await tester.tap(find.text(fileSize(3 * 1024 * 1024)));
    await tester.pumpAndSettle();
    expect(loads, 3);
    expect(find.byIcon(Icons.download), findsNothing);
  });
}
