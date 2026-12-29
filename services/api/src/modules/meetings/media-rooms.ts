import { RoomServiceClient } from 'livekit-server-sdk';
import type { Env } from '../../config/env.js';

export const MEDIA_ROOMS = Symbol('MEDIA_ROOMS');

/** What a host may ask of the media server. */
export interface MediaRooms {
  close(room: string): Promise<void>;
  remove(room: string, identity: string): Promise<void>;
  /** Lets someone already in the room send sound and picture, or stops it. */
  publish(room: string, identity: string, allowed: boolean): Promise<void>;
}

/** A room or a person that already left is not an error. */
const gone = (error: unknown) => {
  if ((error as { status?: number }).status !== 404) throw error;
};

export function liveKitRooms(env: Env): MediaRooms {
  const client = () =>
    new RoomServiceClient(
      env.LIVEKIT_URL!.replace(/^ws/, 'http'),
      env.LIVEKIT_API_KEY,
      env.LIVEKIT_API_SECRET,
    );
  return {
    close: (room) => client().deleteRoom(room).catch(gone),
    remove: (room, identity) => client().removeParticipant(room, identity).catch(gone),
    publish: (room, identity, allowed) =>
      client()
        .updateParticipant(room, identity, {
          permission: { canPublish: allowed, canSubscribe: true, canPublishData: true },
        })
        .then(() => undefined)
        .catch(gone),
  };
}

/** Asks the media server for its rooms: tells whether the address and keys are right. */
export async function checkLiveKit(env: Env): Promise<string> {
  const client = new RoomServiceClient(
    env.LIVEKIT_URL!.replace(/^ws/, 'http'),
    env.LIVEKIT_API_KEY,
    env.LIVEKIT_API_SECRET,
  );
  let timer: NodeJS.Timeout | undefined;
  try {
    await Promise.race([
      client.listRooms(),
      new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error('timeout')), 8_000);
      }),
    ]);
    return 'ok';
  } catch (error) {
    const { status } = error as { status?: number };
    if (status === 401 || status === 403) return 'keys refused';
    return status ? `server answered ${status}` : 'server unreachable';
  } finally {
    clearTimeout(timer);
  }
}
