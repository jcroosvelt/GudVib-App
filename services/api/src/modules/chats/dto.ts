import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBase64,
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
const MAX_CIPHERTEXT = 87_380;
/** Base64 of 512 KiB: a message may carry a voice note. */
const MAX_MESSAGE = 699_052;
const MAX_DEVICES = 20;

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
}

export class ChatDevice {
  @ApiProperty()
  deviceId: string;

  @ApiProperty()
  identity: string;

  @ApiProperty()
  signatureKey: string;
}

export class Chat {
  @ApiProperty()
  id: string;

  /** Number of changes to the group of devices. Zero: not set up yet. */
  @ApiProperty()
  epoch: number;

  @ApiProperty({ type: Peer })
  peer: Peer;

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

  @ApiProperty({ enum: ['message', 'commit', 'welcome'] })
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
}
