import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/status_animation.dart';
import 'package:gudvib/core/widgets/status_style.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every movement and every background draw', (tester) async {
    for (final motion in TextMotion.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 320,
              child: AnimatedStatusText(
                const StyledStatusText('Merci mon Dieu !'),
                motion: motion,
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 420));
        expect(tester.takeException(), isNull, reason: motion.name);
      }
    }
    for (final colors in statusGradients) {
      await tester.pumpWidget(MaterialApp(home: StatusBackdrop(colors)));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
