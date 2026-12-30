import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/settings/preferences.dart';

void main() {
  test('the choices of the conversations are kept', () {
    const chosen = Preferences(
      bubbleCorners: 4,
      listLines: 3,
      swipeAction: SwipeAction.mute,
      ownBrowser: false,
      tapForNext: false,
      raiseToListen: false,
      raiseToTalk: true,
      pauseForRecording: false,
      pauseForVoice: false,
      microphone: '7',
      distanceUnit: DistanceUnit.miles,
    );
    final read = Preferences.fromJson(chosen.toJson());
    expect(read.toJson(), chosen.toJson());
    expect(read.swipeAction, SwipeAction.mute);
    expect(read.distanceUnit, DistanceUnit.miles);
  });

  test('a phone that never chose gets the usual behaviour', () {
    final read = Preferences.fromJson(const {});
    expect(read.listLines, 2);
    expect(read.swipeAction, SwipeAction.archive);
    expect(read.ownBrowser, isTrue);
    expect(read.raiseToTalk, isFalse);
  });
}
