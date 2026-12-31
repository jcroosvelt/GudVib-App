import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/media/presentation/media_views.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a video is brought in by its button, without being opened', (
    tester,
  ) async {
    var loads = 0;
    final video = MediaRef(
      id: '00000000-0000-0000-0000-000000000001',
      key: 'k',
      mime: 'video/mp4',
      size: 2 * 1024 * 1024,
      width: 640,
      height: 360,
      seconds: 5,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MediaContent(video, () async {
              loads++;
              return Uint8List(1);
            }, held: () async => false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(fileSize(video.size)));
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.text(fileSize(video.size)), findsNothing);
    expect(find.byType(MediaViewer), findsNothing);
  });
}
