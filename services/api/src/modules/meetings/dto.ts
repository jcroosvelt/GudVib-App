import { ApiProperty } from '@nestjs/swagger';
import { IsUUID } from 'class-validator';

export class Meeting {
  @ApiProperty({ example: 'abc-defg-hij' })
  code!: string;
}

export class MeetingAccess {
  /** Address of the media server. */
  url!: string;
  /** Lets this device, and no other, enter this meeting for a few minutes. */
  token!: string;
  host!: boolean;
}

export class RemoveParticipantBody {
  /** Identity of the participant in the meeting. */
  @IsUUID()
  deviceId!: string;
}
