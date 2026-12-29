import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export const LEVELS = ['info', 'warning', 'celebration'] as const;
export const DECISIONS = ['actioned', 'dismissed'] as const;

export class AnnouncementBody {
  @ApiProperty()
  @IsString()
  @MaxLength(80)
  title: string;

  @ApiProperty()
  @IsString()
  @MaxLength(600)
  text: string;

  @ApiProperty({ enum: LEVELS })
  @IsIn(LEVELS)
  level: (typeof LEVELS)[number];

  /** How long it stays up. */
  @ApiProperty({ minimum: 1, maximum: 90 })
  @IsInt()
  @Min(1)
  @Max(90)
  days: number;
}

export class DecisionBody {
  @ApiProperty({ enum: DECISIONS })
  @IsIn(DECISIONS)
  decision: (typeof DECISIONS)[number];
}

export class ChannelFlagsBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  verified?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  suspended?: boolean;
}

export class SupportReplyBody {
  @ApiProperty()
  @IsString()
  @MaxLength(2000)
  reply: string;
}

export class SwitchesBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  signupsClosed?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  channelCreationClosed?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  publishingPaused?: boolean;
}

export class VersionBody {
  @ApiProperty({ example: '0.1.0' })
  @Matches(/^\d{1,5}\.\d{1,5}\.\d{1,5}$/)
  minimumVersion: string;

  @ApiProperty({ example: '0.1.0' })
  @Matches(/^\d{1,5}\.\d{1,5}\.\d{1,5}$/)
  latestVersion: string;
}
