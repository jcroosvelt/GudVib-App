import { ApiProperty } from '@nestjs/swagger';
import { IsIn, IsUUID } from 'class-validator';

export const CALL_MEDIA = ['audio', 'video'] as const;
export type CallMedia = (typeof CALL_MEDIA)[number];

export class StartCallBody {
  @IsUUID()
  chatId!: string;

  @IsIn(CALL_MEDIA)
  media!: CallMedia;
}

export class CallAccess {
  id!: string;
  /** Address of the media server. */
  url!: string;
  /** Lets this device, and no other, enter this call for a few minutes. */
  token!: string;
}

export class CallSummary {
  id!: string;
  chatId!: string;
  /** The other person. */
  username!: string;
  displayName!: string;
  @ApiProperty({ enum: CALL_MEDIA })
  media!: CallMedia;
  outgoing!: boolean;
  /** ringing, ongoing, ended, missed or declined. */
  state!: string;
  startedAt!: string;
  /** Length of an answered call, once over. */
  @ApiProperty({ type: Number, nullable: true })
  seconds!: number | null;
}

export class CallList {
  @ApiProperty({ type: [CallSummary] })
  items!: CallSummary[];
}
