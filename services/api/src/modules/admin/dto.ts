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

export const USER_STATUSES = ['active', 'suspended'] as const;
export const TONES = ['info', 'party', 'alert'] as const;
export const SWITCHES = ['signups.closed', 'channels.creation_paused'] as const;
export const PLATFORMS = ['android', 'ios', 'web'] as const;
export const USER_DECISIONS = ['dismiss', 'suspend'] as const;
export const CHANNEL_DECISIONS = ['dismiss', 'remove_post', 'suspend_channel'] as const;
const VERSION = /^\d{1,5}\.\d{1,5}\.\d{1,5}$/;

export class UserReportDecision {
  @ApiProperty({ enum: USER_DECISIONS })
  @IsIn(USER_DECISIONS)
  decision: (typeof USER_DECISIONS)[number];
}

export class ChannelReportDecision {
  @ApiProperty({ enum: CHANNEL_DECISIONS })
  @IsIn(CHANNEL_DECISIONS)
  decision: (typeof CHANNEL_DECISIONS)[number];
}

export class ChannelModeration {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  verified?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  suspended?: boolean;
}

export class SupportAnswer {
  /** Absent or empty: handled without a word. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  reply?: string;
}

export class AnnouncementBody {
  @ApiProperty()
  @IsString()
  @MaxLength(80)
  title: string;

  @ApiProperty()
  @IsString()
  @MaxLength(500)
  text: string;

  @ApiProperty({ enum: TONES })
  @IsIn(TONES)
  tone: (typeof TONES)[number];

  /** How long it is shown. */
  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(90)
  days: number;
}

export class SwitchBody {
  @ApiProperty()
  @IsBoolean()
  enabled: boolean;
}

export class VersionsBody {
  @ApiProperty()
  @Matches(VERSION)
  minimum: string;

  @ApiProperty()
  @Matches(VERSION)
  latest: string;
}

/** Rows as the database gives them; their fields are described in AdminService. */
export class AdminList {
  @ApiProperty({ type: 'array', items: { type: 'object', additionalProperties: true } })
  items: Record<string, unknown>[];
}

export class Announcement {
  @ApiProperty()
  id: string;

  @ApiProperty()
  title: string;

  @ApiProperty()
  text: string;

  @ApiProperty({ enum: TONES })
  tone: (typeof TONES)[number];

  @ApiProperty()
  createdAt: Date;

  @ApiProperty()
  expiresAt: Date;
}

export class Announcements {
  @ApiProperty({ type: [Announcement] })
  items: Announcement[];
}
