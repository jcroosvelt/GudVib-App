import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class PushBody {
  /** The address Firebase gave this installation. */
  @ApiProperty()
  @IsString()
  @MaxLength(4096)
  @Matches(/^[\w:-]+$/)
  token: string;

  /** The language of the application, for the words shown. */
  @ApiProperty({ enum: ['fr', 'en', 'es', 'pt'] })
  @IsIn(['fr', 'en', 'es', 'pt'])
  language: string;

  @ApiProperty()
  @IsBoolean()
  direct: boolean;

  @ApiProperty()
  @IsBoolean()
  groups: boolean;

  /** Conversations this device wants no notification for. */
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(1000)
  @IsUUID('all', { each: true })
  muted: string[];

  /** Android's version code of the application, to say when one is waiting. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  build?: number;

  /** Publications of followed channels and public groups. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  channels?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  statuses?: boolean;

  /** Someone reacted to a message of this account. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  reactions?: boolean;

  /** Someone asks to connect; as `direct` when left out. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  requests?: boolean;

  /** A number of this account's phone book has just joined. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  joined?: boolean;

  /** A message was pinned in a conversation. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  pinned?: boolean;

  /** Accounts or groups whose statuses are not announced. */
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(1000)
  @IsUUID('all', { each: true })
  mutedStatuses?: string[];

  /** The application writes its notifications itself, from data alone. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  rich?: boolean;
}

/** The address of this phone, to stop telling it about other accounts. */
export class PushTokenBody {
  @ApiProperty()
  @IsString()
  @MaxLength(4096)
  @Matches(/^[\w:-]+$/)
  token: string;
}

/** The sounds chosen on a phone; 0 is silent, large numbers are its own files. */
export class PushSoundsBody {
  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(2_000_000_000)
  direct: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(2_000_000_000)
  groups: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(2_000_000_000)
  ringtone: number;
}
