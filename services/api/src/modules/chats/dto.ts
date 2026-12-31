import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsBase64,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { Type } from 'class-transformer';

/** Base64 of the 64 KiB an envelope may hold. */
/** A change to a group of 5,000 people: under 3 MiB, in base64. */
const MAX_CIPHERTEXT = 3_000_000;
/** Base64 of 512 KiB: a message may carry a voice note. */
const MAX_MESSAGE = 699_052;
/** Devices added to a group in one change: a large group grows by batches. */
const MAX_DEVICES = 250;

export class OpenDirectChatBody {
  @ApiProperty()
  @IsString()
  @MaxLength(31)
  username: string;
}

export class Peer {
  @ApiProperty()
  userId: string;

  @ApiProperty()
  username: string;

  @ApiProperty()
  displayName: string;

  @ApiProperty()
  nameColor: number;
}

export class ChatDevice {
  @ApiProperty()
  deviceId: string;

  @ApiProperty()
  identity: string;

  @ApiProperty()
  signatureKey: string;
}

export class Member extends Peer {
  @ApiProperty({ enum: ['owner', 'admin', 'member'] })
  role: 'owner' | 'admin' | 'member';
}

/** What plain members may do, besides reading. Administrators always may. */
export class GroupSettings {
  /** Enforced by each device: the server cannot tell messages apart. */
  @ApiProperty()
  @IsBoolean()
  membersCanSend: boolean;

  @ApiProperty()
  @IsBoolean()
  membersCanAdd: boolean;

  /** Name and photo. They are encrypted, so each device enforces it. */
  @ApiProperty()
  @IsBoolean()
  membersCanEdit: boolean;
}

export class CreateGroupBody {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(250)
  @IsString({ each: true })
  @MaxLength(31, { each: true })
  usernames: string[];

  /** The one who creates it is shown to others as "Admin". */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  anonymous?: boolean;
}

export class AnonymityBody {
  @ApiProperty()
  @IsBoolean()
  anonymous: boolean;
}

export class MemberBody {
  @ApiProperty()
  @IsString()
  @MaxLength(31)
  username: string;
}

export class RoleBody {
  @ApiProperty({ enum: ['admin', 'member'] })
  @IsIn(['admin', 'member'])
  role: 'admin' | 'member';
}

export class Chat {
  @ApiProperty()
  id: string;

  /** Number of changes to the group of devices. Zero: not set up yet. */
  @ApiProperty()
  epoch: number;

  @ApiProperty({ enum: ['direct', 'group'] })
  kind: 'direct' | 'group';

  @ApiPropertyOptional({ type: GroupSettings })
  settings?: GroupSettings;

  /** The other person of a direct chat. */
  @ApiPropertyOptional({ type: Peer })
  peer?: Peer;

  /** The owner of this group is shown to others as "Admin". */
  @ApiPropertyOptional()
  ownerAnonymous?: boolean;

  /** Members of a group. */
  @ApiPropertyOptional({ type: [Member] })
  members?: Member[];

  /** People invited to a group who have not answered. */
  @ApiPropertyOptional({ type: [Peer] })
  invited?: Peer[];

  /** Accounts that left, whose devices may not have been removed yet. */
  @ApiPropertyOptional({ type: [String] })
  formerMemberIds?: string[];

  /** Devices that must be in the conversation. */
  @ApiProperty({ type: [ChatDevice] })
  devices: ChatDevice[];
}

export class ClaimBody {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(MAX_DEVICES)
  @IsUUID('all', { each: true })
  deviceIds: string[];
}

export class CommitBody {
  /** The epoch the change applies to. */
  @ApiProperty()
  @IsInt()
  @Min(0)
  epoch: number;

  @ApiProperty()
  @IsBase64()
  @MaxLength(MAX_CIPHERTEXT)
  commit: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBase64()
  @MaxLength(MAX_CIPHERTEXT)
  welcome?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_DEVICES)
  @IsUUID('all', { each: true })
  welcomeDeviceIds?: string[];

  /**
   * The sender has no usable group any more (new installation, lost state):
   * `commit` and `welcome` begin a new one, which replaces the old.
   */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  reset?: boolean;
}

export class SendBody {
  /** Chosen by the sender: sending it again stores nothing new. */
  @ApiProperty()
  @IsUUID()
  clientMessageId: string;

  @ApiProperty()
  @IsInt()
  @Min(1)
  epoch: number;

  @ApiProperty()
  @IsBase64()
  @MaxLength(MAX_MESSAGE)
  ciphertext: string;

  /**
   * A message to be read, so the others may be told of it. Left out for what is
   * only housekeeping: receipts, reactions, corrections.
   */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  notify?: boolean;

  /**
   * The account whose status this says was shared again: its phone alone is
   * told, in neutral words.
   */
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  shared?: string;

  /** A status is new: those who want to know are told, in neutral words. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  story?: boolean;

  /** The account whose message this reacts to: its phone alone is told. */
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  reactedTo?: string;

  /** Accounts named with "@" in a group message: they are told even if muted. */
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(50)
  @IsUUID('all', { each: true })
  mentions?: string[];

  /** A message was just pinned for everyone. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  pinned?: boolean;
}

export class Epoch {
  @ApiProperty()
  epoch: number;
}

export class Envelope {
  @ApiProperty()
  id: string;

  @ApiProperty()
  chatId: string;

  @ApiProperty({ enum: ['message', 'commit', 'welcome', 'removed'] })
  kind: string;

  @ApiProperty()
  ciphertext: string;

  @ApiProperty()
  sentAt: string;
}

export class EnvelopeList {
  @ApiProperty({ type: [Envelope] })
  items: Envelope[];
}

export class AckBody {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(200)
  @IsUUID('all', { each: true })
  ids: string[];
}

export class WaitQuery {
  @ApiPropertyOptional({ minimum: 1, maximum: 25 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(25)
  seconds?: number;
}

export class News {
  @ApiProperty()
  waiting: boolean;

  @ApiProperty({ type: [String], description: 'Chats where someone is writing.' })
  typing: string[];

  @ApiProperty({ type: [String], description: 'Chats whose members or invitations changed.' })
  changed: string[];
}

/** An invitation to a group. The group's name is not known to the server. */
export class Invitation {
  @ApiProperty()
  id: string;

  @ApiProperty()
  chatId: string;

  @ApiProperty({ type: Peer })
  inviter: Peer;
}

export class InvitationList {
  @ApiProperty({ type: [Invitation] })
  items: Invitation[];
}
