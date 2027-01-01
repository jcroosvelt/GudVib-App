import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
  IsInt,
  Min,
  Max,
} from 'class-validator';

export const AUDIENCES = ['everyone', 'contacts', 'nobody'] as const;
export type Audience = (typeof AUDIENCES)[number];

export class UpdateProfileBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(100)
  displayName?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(40)
  username?: string;

  /** Empty to remove it. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(400)
  bio?: string;

  /** The colour of the name in groups: 0 is the usual one. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(7)
  nameColor?: number;
}

export class UpdatePrivacyBody {
  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  discoverableBy?: Audience;

  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  invitableBy?: Audience;

  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  avatarVisibility?: Audience;

  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  bioVisibility?: Audience;

  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  presenceVisibility?: Audience;

  @ApiPropertyOptional({ enum: AUDIENCES })
  @IsOptional()
  @IsIn(AUDIENCES)
  storyVisibility?: Audience;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readReceipts?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  typingIndicator?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  profileCapture?: boolean;
}

export class PrivacySettings {
  @ApiProperty({ enum: AUDIENCES })
  discoverableBy: Audience;

  @ApiProperty({ enum: AUDIENCES })
  invitableBy: Audience;

  @ApiProperty({ enum: AUDIENCES })
  avatarVisibility: Audience;

  @ApiProperty({ enum: AUDIENCES })
  bioVisibility: Audience;

  @ApiProperty({ enum: AUDIENCES })
  presenceVisibility: Audience;

  @ApiProperty({ enum: AUDIENCES })
  storyVisibility: Audience;

  @ApiProperty()
  readReceipts: boolean;

  @ApiProperty()
  typingIndicator: boolean;

  @ApiProperty()
  profileCapture: boolean;
}

/** What a person chose to show to their accepted connections. */
export class ShownDetails {
  @ApiPropertyOptional()
  firstName?: string;

  @ApiPropertyOptional()
  lastName?: string;

  @ApiPropertyOptional()
  birthDate?: string;

  @ApiPropertyOptional()
  contactEmail?: string;

  @ApiPropertyOptional()
  city?: string;

  @ApiPropertyOptional()
  situation?: string;
}

/** What one account may see of another. */
export class PublicProfile {
  @ApiProperty()
  username: string;

  @ApiProperty()
  displayName: string;

  @ApiProperty({ type: String, nullable: true })
  bio: string | null;

  /** Whether the viewer's app may capture the screen showing this profile. */
  @ApiProperty()
  captureAllowed: boolean;

  /** Where the two accounts stand: only `accepted` can communicate. */
  @ApiProperty({ enum: ['none', 'sent', 'received', 'accepted'] })
  link: string;

  /** How many like this profile, and whether the viewer is one of them. */
  @ApiPropertyOptional()
  likes?: number;

  @ApiPropertyOptional()
  liked?: boolean;

  /** Only on the profile of an accepted connection. */
  @ApiPropertyOptional({ type: ShownDetails })
  details?: ShownDetails;
}

export class PublicProfileList {
  @ApiProperty({ type: [PublicProfile] })
  items: PublicProfile[];
}

export class LookupBody {
  /** A username, an email address or a `+` phone number. */
  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(254)
  query: string;
}

export class PresenceBody {
  /** False when the application leaves the screen. */
  @ApiProperty()
  @IsBoolean()
  active: boolean;

  /** The usernames whose presence is wanted back. */
  @ApiPropertyOptional({ type: [String], maxItems: 200 })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(200)
  @IsString({ each: true })
  @MaxLength(30, { each: true })
  watch?: string[];
}

export class Presence {
  @ApiProperty()
  username: string;

  @ApiProperty()
  online: boolean;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  lastSeenAt: Date | null;
}

export class PresenceList {
  @ApiProperty({ type: [Presence] })
  items: Presence[];
}
