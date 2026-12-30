import { Body, Controller, Delete, Get, HttpCode, Inject, Put, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { BackupService } from './backup.service.js';
import { Backup, CopyKey, PutBackup } from './dto.js';

@ApiTags('backup')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Throttle({ default: { limit: 20, ttl: 60_000 } })
@Controller('me/backup')
export class BackupController {
  constructor(@Inject(BackupService) private readonly backups: BackupService) {}

  @Get('local-key')
  @ApiOkResponse({ type: CopyKey })
  async localKey(@Auth() auth: AccessClaims): Promise<CopyKey> {
    return { key: await this.backups.copyKey(auth.userId) };
  }

  @Get()
  @ApiOkResponse({ type: Backup })
  read(@Auth() auth: AccessClaims): Promise<Backup> {
    return this.backups.read(auth.userId);
  }

  @Put()
  @HttpCode(204)
  @ApiNoContentResponse()
  write(@Auth() auth: AccessClaims, @Body() body: PutBackup): Promise<void> {
    return this.backups.write(auth.userId, body.payload);
  }

  @Delete()
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(@Auth() auth: AccessClaims): Promise<void> {
    return this.backups.remove(auth.userId);
  }
}
