import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBase64,
  IsIn,
  IsInt,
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

  @ApiProperty()
  url: string;
}

export class Download {
  @ApiProperty()
  url: string;

  @ApiProperty()
  byteSize: number;
}
