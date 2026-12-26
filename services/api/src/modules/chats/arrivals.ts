import { Injectable, type OnModuleDestroy } from '@nestjs/common';

/**
 * Wakes the devices that wait for news. Held in memory: with several servers, a
 * device connected to another one learns it at the end of its wait.
 */
@Injectable()
export class Arrivals implements OnModuleDestroy {
  private readonly waiting = new Map<string, () => void>();

  /** One wait per device: a new one ends the previous. */
  listen(deviceId: string, milliseconds: number) {
    this.wake(deviceId);
    let done!: () => void;
    const woken = new Promise<void>((resolve) => {
      const timer = setTimeout(() => done(), milliseconds);
      done = () => {
        clearTimeout(timer);
        if (this.waiting.get(deviceId) === done) this.waiting.delete(deviceId);
        resolve();
      };
    });
    this.waiting.set(deviceId, done);
    return { woken, cancel: done };
  }

  wake(deviceId: string) {
    this.waiting.get(deviceId)?.();
  }

  onModuleDestroy() {
    for (const done of this.waiting.values()) done();
  }
}
