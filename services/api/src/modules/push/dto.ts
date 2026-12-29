import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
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
}

/** The sounds chosen on a phone; 0 is silent. */
export class PushSoundsBody {
  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(20)
  direct: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(20)
  groups: number;

  @ApiProperty()
  @IsInt()
  @Min(0)
  @Max(20)
  ringtone: number;
}
