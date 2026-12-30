import { ApiProperty } from '@nestjs/swagger';
import { IsString, Matches, MaxLength } from 'class-validator';

export class ReleaseBody {
  /** The release that holds the file just sent. */
  @ApiProperty({ example: 'v1.1.1-5' })
  @IsString()
  @Matches(/^v\d{1,3}(\.\d{1,3}){1,3}-\d{1,9}$/)
  tag: string;

  /** What is new, shown in the team's message. */
  @ApiProperty()
  @IsString()
  @MaxLength(500)
  notes: string;
}

export class Release {
  @ApiProperty() version: string;
  @ApiProperty() build: number;
  @ApiProperty() size: number;
  @ApiProperty() sha256: string;
  @ApiProperty() notes: string;
  /** The team's message that carries the button. */
  @ApiProperty({ type: String, nullable: true }) postId: string | null;
  @ApiProperty() url: string;
}

export class LatestRelease {
  @ApiProperty({ type: Release, nullable: true }) release: Release | null;
}

export class AdminRelease {
  @ApiProperty() id: string;
  @ApiProperty() version: string;
  @ApiProperty() build: number;
  @ApiProperty() size: number;
  @ApiProperty() status: string;
  @ApiProperty() at: string;
}

export class AdminReleaseList {
  @ApiProperty({ type: [AdminRelease] }) items: AdminRelease[];
}
