import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBase64,
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Min,
} from 'class-validator';

export class CreateUploadBody {
  @ApiProperty({ description: 'Size of the encrypted file.' })
  @IsInt()
  @Min(1)
  byteSize: number;

  @ApiProperty({ enum: ['message', 'status', 'post'] })
  @IsIn(['message', 'status', 'post'])
  purpose: 'message' | 'status' | 'post';

  @ApiProperty({ required: false, description: 'A large file is then sent in parts.' })
  @IsOptional()
  @IsBoolean()
  resumable?: boolean;
}

export class CompleteUploadBody {
  @ApiProperty({ type: [String], description: 'Conversations that may fetch it.' })
  @IsArray()
  @ArrayMaxSize(200)
  @IsUUID('all', { each: true })
  chatIds: string[];

  @ApiProperty({ description: 'SHA-256 of the encrypted file, base64.' })
  @IsString()
  @IsBase64()
  @Length(44, 44)
  digest: string;
}

export class Upload {
  @ApiProperty()
  id: string;

  @ApiProperty({ description: 'Empty when the file is sent in parts.' })
  url: string;

  @ApiProperty({ required: false })
  partSize?: number;
}

export class Parts {
  @ApiProperty({ type: [Number], description: 'Parts that arrived.' })
  done: number[];

  @ApiProperty()
  partSize: number;

  @ApiProperty({ description: 'The whole file is already there.' })
  complete: boolean;
}

export class PartLink {
  @ApiProperty()
  url: string;
}

export class Download {
  @ApiProperty()
  url: string;

  @ApiProperty()
  byteSize: number;
}
