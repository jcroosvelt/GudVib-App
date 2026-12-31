import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBase64,
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  ValidateNested,
} from 'class-validator';
import { PostBody } from '../channels/dto.js';

export const EVERY_DAYS = [0, 1, 3, 7];

export class NewScheduledBody {
  /** Chosen by the device: sending it again stores nothing new. */
  @ApiProperty()
  @IsUUID()
  id: string;

  @ApiProperty({ enum: ['chat', 'status', 'post'] })
  @IsIn(['chat', 'status', 'post'])
  kind: 'chat' | 'status' | 'post';

  @ApiProperty()
  @IsDateString()
  at: string;

  /** 0: once. Repeating is for Premium. */
  @ApiProperty({ enum: EVERY_DAYS })
  @IsInt()
  @IsIn(EVERY_DAYS)
  everyDays: number;

  /** IANA name of where the writer is, so a repeat keeps its hour. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(64)
  zone?: string;

  /** The content, encrypted by the device with a key the server never sees. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBase64()
  @MaxLength(87380)
  sealed?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  chatIds?: string[];

  /** Files already uploaded, held until they leave. */
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(3)
  @IsUUID('all', { each: true })
  mediaIds?: string[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  channelId?: string;

  @ApiPropertyOptional({ type: [PostBody] })
  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(3)
  @ValidateNested({ each: true })
  @Type(() => PostBody)
  posts?: PostBody[];
}

export class ScheduledItem {
  @ApiProperty()
  id: string;

  /** The next time it leaves. */
  @ApiProperty()
  at: string;

  @ApiProperty()
  everyDays: number;
}

export class ScheduledList {
  @ApiProperty({ type: [ScheduledItem] })
  items: ScheduledItem[];
}

export class ScheduledContent {
  @ApiProperty()
  sealed: string;
}

export class ReleaseResult {
  /** When the next one is due, if any. */
  @ApiProperty({ nullable: true, type: String })
  next: string | null;
}
