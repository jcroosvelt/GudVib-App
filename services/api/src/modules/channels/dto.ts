import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBase64,
  IsBoolean,
  IsDateString,
  IsIn,
  IsInt,
  Max,
  Min,
  IsOptional,
  IsString,
  IsUUID,
  IsUrl,
  Matches,
  MaxLength,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export const REACTIONS = ['👍', '❤️', '😂', '😮', '😢', '🙏'] as const;
export const REPORT_REASONS = ['spam', 'abuse', 'illegal', 'sexual', 'violence', 'other'] as const;

export class CreateChannelBody {
  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  name: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;

  /** Every channel is open to anyone, under this name. */
  @ApiProperty()
  @Matches(/^[a-z][a-z0-9_.]{2,29}$/)
  handle: string;

  /** In a group every member writes; in a channel only those who run it. */
  @ApiPropertyOptional({ enum: ['channel', 'group'] })
  @IsOptional()
  @IsIn(['channel', 'group'])
  kind?: 'channel' | 'group';

  /** Reserved to adults. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  adult?: boolean;

  /** For a public group: its owner is shown to others as "Admin". */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  ownerAnonymous?: boolean;
}

export class UpdateChannelBody {
  /** A small square JPEG in base64; empty removes the picture. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(90_000)
  @Matches(/^[A-Za-z0-9+/]*={0,2}$/)
  photo?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  commentsEnabled?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  reactionsEnabled?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  adult?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  ownerAnonymous?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  forwardingAllowed?: boolean;
}

export class PostPreview {
  @ApiProperty()
  @IsUrl({ protocols: ['https', 'http'], require_protocol: true })
  @MaxLength(2000)
  url: string;

  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(300)
  description?: string;

  /** A small JPEG in base64. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBase64()
  @MaxLength(60000)
  image?: string;
}

/** A sealed file and what opens it, as the publisher's device describes it. */
export class PostMedia {
  @ApiProperty()
  @IsUUID()
  id: string;

  @ApiProperty()
  @IsBase64()
  @MaxLength(44)
  key: string;

  @ApiProperty()
  @Matches(/^[a-z]+\/[A-Za-z0-9.+-]{1,100}$/)
  mime: string;

  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(262_144_000)
  size: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(20000)
  width: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(20000)
  height: number;

  /** For a video. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  seconds?: number;

  /** A small JPEG in base64. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBase64()
  @MaxLength(24000)
  thumb?: string;

  /** For a file sent as it is. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  name?: string;
}

/** How a text status looks, as the editor names it. */
export class StatusStyle {
  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(99)
  background: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(99)
  font: number;

  @ApiProperty()
  @Matches(/^[a-zA-Z]{1,30}$/)
  effect: string;

  @ApiProperty()
  @Matches(/^[a-zA-Z]{1,30}$/)
  motion: string;
}

export class PostBody {
  /** May be empty when a file is attached. */
  @ApiProperty()
  @IsString()
  @MaxLength(4000)
  text: string;

  @ApiPropertyOptional({ type: PostMedia })
  @IsOptional()
  @ValidateNested()
  @Type(() => PostMedia)
  media?: PostMedia;

  /** Show who wrote it. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  signed?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  commentsEnabled?: boolean;

  /** Publish later. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  publishAt?: string;

  /** Chosen by the phone: the same publication sent twice is kept once. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  clientId?: string;

  /** Publishes a status that lasts this long, for those who run the place. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(7)
  statusDays?: number;

  @ApiPropertyOptional({ type: StatusStyle })
  @IsOptional()
  @ValidateNested()
  @Type(() => StatusStyle)
  statusStyle?: StatusStyle;

  /** Made by the publisher's device from the first link of the text. */
  @ApiPropertyOptional({ type: PostPreview })
  @IsOptional()
  @ValidateNested()
  @Type(() => PostPreview)
  preview?: PostPreview;
}

export class EditPostBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(4000)
  text?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  pinned?: boolean;

  /** Opens or closes the comments of one publication of a channel. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  commentsEnabled?: boolean;
}

export class ReactionBody {
  /** Empty takes the reaction back. */
  @ApiProperty()
  @IsIn([...REACTIONS, ''])
  emoji: string;
}

export class CommentBody {
  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(1000)
  text: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  replyTo?: string;
}

export class MuteBody {
  @ApiProperty()
  @IsBoolean()
  muted: boolean;
}

export class ChannelRoleBody {
  @ApiProperty({ enum: ['admin', 'subscriber'] })
  @IsIn(['admin', 'subscriber'])
  role: 'admin' | 'subscriber';
}

export class ChannelReportBody {
  @ApiProperty({ enum: REPORT_REASONS })
  @IsIn(REPORT_REASONS)
  reason: (typeof REPORT_REASONS)[number];

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  postId?: string;
}

export class Channel {
  /** `team` or `ads` for the operator's own accounts, followed by everyone. */
  @ApiPropertyOptional({ enum: ['team', 'ads', 'admin'], nullable: true })
  official?: 'team' | 'ads' | 'admin' | null;

  @ApiProperty() id: string;
  @ApiProperty({ enum: ['channel', 'group'] }) kind: 'channel' | 'group';
  @ApiProperty({ type: String, nullable: true }) handle: string | null;
  @ApiProperty() name: string;
  @ApiProperty() description: string;
  @ApiProperty() photo: string;
  @ApiProperty() verified: boolean;
  @ApiProperty() commentsEnabled: boolean;
  @ApiProperty() reactionsEnabled: boolean;
  @ApiProperty() forwardingAllowed: boolean;
  @ApiProperty() adult: boolean;
  @ApiProperty() ownerAnonymous: boolean;
  @ApiProperty() subscribers: number;
  /** Null when the reader has not subscribed. */
  @ApiProperty({ type: String, nullable: true, enum: ['owner', 'admin', 'subscriber'] })
  role: 'owner' | 'admin' | 'subscriber' | null;
  @ApiProperty() muted: boolean;
  @ApiProperty() unread: number;
  @ApiProperty({ type: String, nullable: true }) lastText: string | null;
  @ApiProperty({ type: String, nullable: true }) lastAt: string | null;
}

export class ChannelList {
  @ApiProperty({ type: [Channel] }) channels: Channel[];
}

export class Reaction {
  @ApiProperty() emoji: string;
  @ApiProperty() count: number;
}

export class ChannelPost {
  @ApiProperty() id: string;
  @ApiProperty() text: string;
  /** Display name of who wrote it, when signed. */
  @ApiProperty({ type: String, nullable: true }) author: string | null;
  /** Their pseudo, in a group only: a channel names nobody by it. */
  @ApiProperty({ type: String, nullable: true }) authorUsername: string | null;
  @ApiProperty({ type: Number, nullable: true }) authorColor: number | null;
  @ApiProperty() mine: boolean;
  @ApiProperty() publishAt: string;
  @ApiProperty() scheduled: boolean;
  @ApiProperty() edited: boolean;
  @ApiProperty() pinned: boolean;
  @ApiProperty() views: number;
  @ApiProperty() comments: number;
  @ApiProperty() commentsEnabled: boolean;
  @ApiProperty({ type: [Reaction] }) reactions: Reaction[];
  @ApiProperty() myReaction: string;
  @ApiProperty({ type: PostPreview, nullable: true }) preview: PostPreview | null;
  @ApiProperty({ type: PostMedia, nullable: true }) media: PostMedia | null;
}

export class ChannelPosts {
  @ApiProperty({ type: [ChannelPost] }) posts: ChannelPost[];
  @ApiProperty() more: boolean;
}

export class ChannelComment {
  @ApiProperty() id: string;
  @ApiProperty() text: string;
  @ApiProperty({ type: String, nullable: true }) replyTo: string | null;
  @ApiProperty() createdAt: string;
  @ApiProperty() mine: boolean;
  /** Written by those who run the channel: shown under its name. */
  @ApiProperty() staff: boolean;
}

export class ChannelAdmin {
  @ApiProperty() displayName: string;
  @ApiProperty() username: string;
  @ApiProperty({ enum: ['owner', 'admin'] }) role: string;
}

export class ChannelAdmins {
  @ApiProperty({ type: [ChannelAdmin] }) admins: ChannelAdmin[];
}

export class ChannelComments {
  @ApiProperty({ type: [ChannelComment] }) comments: ChannelComment[];
}

export class OfficialStatus {
  @ApiProperty() id: string;
  @ApiProperty() channelId: string;
  /** Null for a channel or a public group followed. */
  @ApiPropertyOptional({ nullable: true }) official?: string | null;
  @ApiProperty() name: string;
  @ApiProperty() group: boolean;
  @ApiPropertyOptional({ nullable: true }) photo?: string | null;
  @ApiProperty() text: string;
  @ApiPropertyOptional({ type: PostMedia, nullable: true }) media?: PostMedia | null;
  @ApiPropertyOptional({ type: StatusStyle, nullable: true }) style?: StatusStyle | null;
  @ApiProperty() publishAt: Date;
  @ApiProperty() until: Date;
  /** Told to administrators only. */
  @ApiPropertyOptional({ nullable: true }) views?: number | null;
}

export class OfficialStatuses {
  @ApiProperty({ type: [OfficialStatus] }) items: OfficialStatus[];
}
