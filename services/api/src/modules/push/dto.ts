import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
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
}
