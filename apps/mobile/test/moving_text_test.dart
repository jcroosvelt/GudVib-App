import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/moving_text.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(WidgetTester tester, String text) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SizedBox(width: 120, child: MovingText(text))),
  ),
);

void main() {
  testWidgets('a short line stays still, a long one slides', (tester) async {
    await _show(tester, 'en ligne');
    expect(find.byType(SingleChildScrollView), findsNothing);

    await _show(tester, 'Vu aujourd’hui à 21:40, il y a un instant');
    final line = find.textContaining('Vu').first;
    final start = tester.getTopLeft(line).dx;
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.getTopLeft(line).dx, lessThan(start - 40));
    await tester.pumpWidget(const SizedBox());
  });
}
