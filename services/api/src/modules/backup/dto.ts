import { ApiProperty } from '@nestjs/swagger';
import { IsBase64, IsNotEmpty, MaxLength } from 'class-validator';

/** 1 MiB of ciphertext, the limit of the table, written in base64. */
export const MAX_BACKUP_BASE64 = Math.ceil((1024 * 1024) / 3) * 4;

export class PutBackup {
  /** Sealed on the device: the server has no key and cannot read it. */
  @ApiProperty()
  @IsNotEmpty()
  @IsBase64()
  @MaxLength(MAX_BACKUP_BASE64)
  payload: string;
}

export class Backup {
  @ApiProperty({ type: String, nullable: true })
  payload: string | null;

  @ApiProperty({ type: String, nullable: true })
  updatedAt: string | null;
}

export class CopyKey {
  /** 32 bytes in base64, for the copy kept on the phone. */
  @ApiProperty()
  key: string;
}
