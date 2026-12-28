import { Inject, Injectable, Logger } from '@nestjs/common';
import { PurgeService } from '../../database/purge.service.js';
import { MediaService } from '../media/media.service.js';

const HOUR_MS = 3_600_000;

/**
 * Erases what has expired, where no timer can be trusted: a server that only
 * runs while it answers (`SHARED_STATE`).
 */
@Injectable()
export class MaintenanceService {
  private readonly logger = new Logger(MaintenanceService.name);
  private last = 0;

  constructor(
    @Inject(PurgeService) private readonly purge: PurgeService,
    @Inject(MediaService) private readonly media: MediaService,
  ) {}

  async run(): Promise<void> {
    this.last = Date.now();
    // Files first: the purge function leaves them to the sweep.
    await this.media.sweep();
    await this.purge.purge();
  }

  /** At most hourly for one server, on the way of a request. */
  async runIfDue(): Promise<void> {
    if (Date.now() - this.last < HOUR_MS) return;
    await this.run().catch((error: Error) => this.logger.warn(`Maintenance failed: ${error.name}`));
  }
}
