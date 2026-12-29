import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/crop.dart';
import 'package:gudvib/features/media/data/media_prepare.dart';
import 'package:gudvib/features/media/presentation/crop_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

Uint8List _picture(int width, int height) =>
    img.encodeJpg(img.Image(width: width, height: height));

void main() {
  test('a photo leaves as framed, and the frame turns with it', () {
    const left = CropArea(0, 0, 0.5, 1);
    final cut = compressPhoto(_picture(400, 200), crop: left)!;
    expect((cut.width, cut.height), (200, 200));
    final turned = compressPhoto(
      _picture(400, 200),
      quarterTurns: 1,
      crop: const CropArea(0, 0, 1, 0.25),
    )!;
    expect((turned.width, turned.height), (200, 100));
    expect(left.turned(), const CropArea(0, 0, 1, 0.5));
  });

  testWidgets('a corner is dragged to reframe', (tester) async {
    final picture = _picture(300, 300);
    CropArea? kept;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                kept = await cropPicture(context, picture, square: true),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    // The picture is decoded outside the test's own clock.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      if (find.byKey(const Key('crop-frame')).evaluate().isNotEmpty) break;
    }
    await tester.pump();
    final frame = tester.getRect(find.byKey(const Key('crop-frame')));
    // The picture is square: a margin of 24 around it, centred.
    final side = frame.shortestSide - 48;
    final corner = frame.center - Offset(side / 2, side / 2);
    await tester.timedDragFrom(
      corner,
      Offset(side / 2, side / 2),
      const Duration(milliseconds: 200),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Terminé'));
    await tester.pumpAndSettle();
    expect(kept, isNotNull);
    expect(kept!.right, 1);
    expect(kept!.left, closeTo(0.5, 0.08));
    expect(kept!.top, closeTo(0.5, 0.08));
  });
}
