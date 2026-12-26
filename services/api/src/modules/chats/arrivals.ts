import { Injectable, type OnModuleDestroy } from '@nestjs/common';

/** Waits held at once for one device: a browser may have several tabs. */
const MAX_WAITS = 5;

/** A passing signal about a chat: someone writes in it, or it changed. */
export interface Signal {
  typing?: string;
  changed?: string;
}

/** Ends a wait. */
type Wake = (signal?: Signal) => void;

/**
 * Wakes the devices that wait for news. Held in memory: with several servers, a
 * device connected to another one learns it at the end of its wait.
 */
@Injectable()
export class Arrivals implements OnModuleDestroy {
  private readonly waiting = new Map<string, Set<Wake>>();

  listen(deviceId: string, milliseconds: number) {
    const waits = this.waiting.get(deviceId) ?? new Set<Wake>();
    this.waiting.set(deviceId, waits);
    if (waits.size >= MAX_WAITS) waits.values().next().value?.();
    let done!: Wake;
    const woken = new Promise<Signal | undefined>((resolve) => {
      const timer = setTimeout(() => done(), milliseconds);
      done = (signal) => {
        clearTimeout(timer);
        waits.delete(done);
        if (!waits.size && this.waiting.get(deviceId) === waits) this.waiting.delete(deviceId);
        resolve(signal);
      };
    });
    waits.add(done);
    return { woken, cancel: () => done() };
  }

  /** A signal is not kept: a device that is not waiting misses it. */
  wake(deviceId: string, signal?: Signal) {
    for (const done of this.waiting.get(deviceId) ?? []) done(signal);
  }

  onModuleDestroy() {
    for (const deviceId of this.waiting.keys()) this.wake(deviceId);
  }
}
