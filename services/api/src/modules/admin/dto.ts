import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  Length,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';

export class AdminDay {
  @ApiProperty() day: string;
  @ApiProperty() accounts: number;
}

export class AdminOverview {
  @ApiProperty() accounts: number;
  @ApiProperty() newAccounts: number;
  @ApiProperty() activeToday: number;
  @ApiProperty() activeWeek: number;
  @ApiProperty() suspended: number;
  @ApiProperty() premium: number;
  /** Gourdes received, in all and over thirty days. */
  @ApiProperty() revenue: number;
  @ApiProperty() revenueMonth: number;
  @ApiProperty() channels: number;
  @ApiProperty() groups: number;
  @ApiProperty() openReports: number;
  /** Bytes of encrypted files held for delivery. */
  @ApiProperty() storageBytes: number;
  @ApiProperty() callsToday: number;
  @ApiProperty() livesNow: number;
  @ApiProperty({ type: [AdminDay] }) days: AdminDay[];
}

export class AdminUser {
  @ApiProperty() id: string;
  @ApiProperty() username: string;
  @ApiProperty() displayName: string;
  @ApiProperty() suspended: boolean;
  @ApiProperty() admin: boolean;
  @ApiProperty({ format: 'date-time' }) createdAt: string;
  @ApiProperty({ type: String, format: 'date-time', nullable: true }) premiumUntil: string | null;
  @ApiProperty() devices: number;
  @ApiProperty() reports: number;
}

export class SearchQuery {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(50)
  q?: string;
}

export const USER_ACTIONS = [
  'suspend',
  'restore',
  'sign_out',
  'grant_premium',
  'remove_premium',
  'message',
] as const;

export class UserActionBody {
  @ApiProperty({ enum: USER_ACTIONS })
  @IsIn(USER_ACTIONS)
  action: (typeof USER_ACTIONS)[number];

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(24)
  months?: number;

  /** For `message`: what "@admin" writes to this person. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  text?: string;
}

export class AdminReport {
  @ApiProperty() id: string;
  @ApiProperty({ enum: ['account', 'channel'] }) kind: 'account' | 'channel';
  @ApiProperty() reason: string;
  /** What the reporter wrote, or the public post reported. */
  @ApiProperty() details: string;
  @ApiProperty() target: string;
  @ApiProperty() reporter: string;
  @ApiProperty({ format: 'date-time' }) at: string;
}

export class ReportDecisionBody {
  /** `act` suspends the account or the channel; `delete_post` removes the post. */
  @ApiProperty({ enum: ['dismiss', 'act', 'delete_post'] })
  @IsIn(['dismiss', 'act', 'delete_post'])
  decision: 'dismiss' | 'act' | 'delete_post';
}

export class AdminChannel {
  @ApiProperty() id: string;
  @ApiProperty({ enum: ['channel', 'group'] }) kind: 'channel' | 'group';
  @ApiProperty() name: string;
  @ApiProperty() handle: string;
  @ApiProperty() members: number;
  @ApiProperty() verified: boolean;
  @ApiProperty() suspended: boolean;
}

export class ChannelActionBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  verified?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  suspended?: boolean;
}

export class AdminPlan {
  @ApiProperty() code: string;
  @ApiProperty() months: number;
  /** Null for a price set before they were in dollars: not offered. */
  @ApiProperty({ type: Number, nullable: true }) amountUsdCents: number | null;
  @ApiProperty({ type: Number, nullable: true }) amountHtg: number | null;
  @ApiProperty() active: boolean;
}

export class PlanBody {
  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(24)
  months: number;

  /** In US cents. */
  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(1_000_000)
  amountUsdCents: number;

  @ApiProperty()
  @IsBoolean()
  active: boolean;
}

export class RateBody {
  /** Gourdes for one US dollar. */
  @ApiProperty()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(1)
  @Max(100_000)
  htgPerUsd: number;
}

export class AdminPayment {
  @ApiProperty() username: string;
  @ApiProperty() amountHtg: number;
  @ApiProperty({ type: Number, nullable: true }) amountUsdCents: number | null;
  @ApiProperty() months: number;
  @ApiProperty() method: string;
  @ApiProperty() paid: boolean;
  @ApiProperty({ format: 'date-time' }) at: string;
}

export class AdminGift {
  @ApiProperty() code: string;
  @ApiProperty() months: number;
  @ApiProperty() uses: number;
  @ApiProperty() used: number;
  @ApiProperty() note: string;
  @ApiProperty() active: boolean;
}

export class GiftBody {
  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(24)
  months: number;

  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(10_000)
  uses: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(80)
  note?: string;
}

export class GiftCodeParam {
  @ApiProperty()
  @Matches(/^[A-Z0-9]{8,16}$/)
  code: string;
}

export class AdminPremium {
  @ApiProperty({ type: Number, nullable: true }) htgPerUsd: number | null;
  @ApiProperty({ type: [AdminPlan] }) plans: AdminPlan[];
  @ApiProperty({ type: [AdminPayment] }) payments: AdminPayment[];
  @ApiProperty({ type: [AdminGift] }) gifts: AdminGift[];
}

export class Announcement {
  @ApiProperty() id: string;
  @ApiProperty() title: string;
  @ApiProperty() body: string;
  @ApiProperty({ format: 'date-time' }) endsAt: string;
}

export class AnnouncementBody {
  @ApiProperty()
  @IsString()
  @Length(1, 80)
  title: string;

  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(500)
  body: string;

  /** How many days it stays on screen. */
  @ApiProperty()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(30)
  days: number;
}

export class AdminSettings {
  @ApiProperty() @IsBoolean() registrationsOpen: boolean;
  @ApiProperty() @IsBoolean() livesEnabled: boolean;
  @ApiProperty() @IsBoolean() meetingsEnabled: boolean;
  @ApiProperty() @IsBoolean() paymentsOpen: boolean;
}

export class AdminServices {
  /** `ok`, `off`, or the name of the setting to look at. */
  @ApiProperty() database: string;
  @ApiProperty() files: string;
  @ApiProperty() calls: string;
  @ApiProperty() notifications: string;
  @ApiProperty() payments: string;
}

export class AdminEntry {
  @ApiProperty() admin: string;
  @ApiProperty() action: string;
  @ApiProperty() target: string;
  @ApiProperty({ format: 'date-time' }) at: string;
}

export class AnnouncementList {
  @ApiProperty({ type: [Announcement] }) items: Announcement[];
}

export class AdminUserList {
  @ApiProperty({ type: [AdminUser] }) items: AdminUser[];
}

export class AdminReportList {
  @ApiProperty({ type: [AdminReport] }) items: AdminReport[];
}

export class AdminChannelList {
  @ApiProperty({ type: [AdminChannel] }) items: AdminChannel[];
}

export class AdminEntryList {
  @ApiProperty({ type: [AdminEntry] }) items: AdminEntry[];
}
