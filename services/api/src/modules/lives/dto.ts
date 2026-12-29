import { ApiProperty } from '@nestjs/swagger';
import { ArrayMaxSize, IsArray, IsBoolean, IsUUID } from 'class-validator';

export class StartLiveBody {
  /** With the camera, or sound only. */
  @IsBoolean()
  video!: boolean;
}

export class AnnounceLiveBody {
  /** Accounts that received the key. Only connections are kept. */
  @IsArray()
  @ArrayMaxSize(1000)
  @IsUUID('all', { each: true })
  userIds!: string[];
}

export class LiveAccess {
  id!: string;
  /** Address of the media server. */
  url!: string;
  /** Lets this device, and no other, enter this broadcast for a few minutes. */
  token!: string;
}

export class LiveSummary {
  id!: string;
  hostId!: string;
  video!: boolean;
  @ApiProperty()
  startedAt!: Date;
}

export class LiveList {
  @ApiProperty({ type: [LiveSummary] })
  lives!: LiveSummary[];
}
