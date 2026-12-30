import { ApiProperty } from '@nestjs/swagger';
import { IsInt, IsString, Matches, Max, MaxLength, Min } from 'class-validator';

/** The largest application file taken. */
export const MAX_RELEASE_BYTES = 200 * 1024 * 1024;

export class ReleaseBody {
  @ApiProperty({ example: '1.1.1' })
  @IsString()
  @Matches(/^\d{1,3}(\.\d{1,3}){1,3}$/)
  version: string;

  /** Android's version code: a phone refuses to go back. */
  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(999_999_999)
  build: number;

  @ApiProperty()
  @IsInt()
  @Min(1)
  @Max(MAX_RELEASE_BYTES)
  size: number;

  @ApiProperty()
  @IsString()
  @Matches(/^[0-9a-f]{64}$/)
  sha256: string;

  /** What is new, shown in the team's message. */
  @ApiProperty()
  @IsString()
  @MaxLength(500)
  notes: string;
}

export class ReleaseUpload {
  @ApiProperty() id: string;
  @ApiProperty() uploadUrl: string;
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

/** What the repository's robot has to publish. */
export class WaitingRelease {
  @ApiProperty() tag: string;
  @ApiProperty() version: string;
  @ApiProperty() size: number;
  @ApiProperty() sha256: string;
  /** Where to fetch the file, for a few minutes. */
  @ApiProperty() url: string;
}

export class NextRelease {
  @ApiProperty({ type: WaitingRelease, nullable: true }) release: WaitingRelease | null;
}

export class Confirmation {
  /** Whether nothing is left waiting. */
  @ApiProperty() done: boolean;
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
