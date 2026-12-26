import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/calls/data/meetings_repository.dart';

void main() {
  test('an invitation carries the code and a key drawn on the device', () {
    final invite = MeetingInvite.newFor('abc-defg-hij');
    expect(invite.key, hasLength(43));
    expect(MeetingInvite.newFor('abc-defg-hij').key, isNot(invite.key));

    final read = MeetingInvite.parse('  ${invite.text}\n')!;
    expect((read.code, read.key), (invite.code, invite.key));
    // A code alone, or a shortened key, is not an invitation.
    expect(MeetingInvite.parse(invite.code), isNull);
    expect(
      MeetingInvite.parse(invite.text.substring(0, invite.text.length - 1)),
      isNull,
    );
  });
}
