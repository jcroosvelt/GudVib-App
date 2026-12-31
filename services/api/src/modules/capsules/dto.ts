import { ApiProperty } from '@nestjs/swagger';
import { IsBase64, IsISO8601, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';

export class NewCapsuleBody {
  /** The content, sealed on the device with a key the server never sees. */
  @IsString()
  @IsBase64()
  @MaxLength(87_384)
  sealed!: string;

  /** When it may be handed out. */
  @IsISO8601({ strict: true })
  unlockAt!: string;

  /** A file already uploaded for this conversation, to be held until the date. */
  @IsOptional()
  @IsUUID()
  mediaId?: string;
}

export class CreatedCapsule {
  id!: string;
}

export class CapsuleState {
  unlockAt!: string;
  /** True until the date: nothing of the content comes then. */
  locked!: boolean;
  @ApiProperty({ type: String, nullable: true })
  sealed!: string | null;
}
