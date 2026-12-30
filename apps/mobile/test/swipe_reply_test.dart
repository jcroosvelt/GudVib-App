import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/swipe_to_reply.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('pulling a message to the right answers it', (tester) async {
    var answered = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              SwipeToReply(
                onReply: () => answered++,
                child: const SizedBox(height: 60, child: Text('salut')),
              ),
            ],
          ),
        ),
      ),
    );
    final start = tester.getTopLeft(find.text('salut'));

    // Too short a pull, or the wrong way, does nothing.
    await tester.drag(find.text('salut'), const Offset(40, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.text('salut'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(answered, 0);

    await tester.drag(find.text('salut'), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(answered, 1);
    expect(tester.getTopLeft(find.text('salut')), start);
  });
}
