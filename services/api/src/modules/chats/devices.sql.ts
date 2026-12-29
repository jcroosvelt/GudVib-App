/** A session that can still fetch what its device is sent. */
const LIVE = `s.revoked_at IS NULL AND s.expires_at > now()`;

/** A device that was not removed and has published its keys. */
const usable = (d: string) => `${d}.status <> 'revoked' AND ${d}.identity_public_key IS NOT NULL`;

/**
 * On a row `d` of user_devices: whether what its account is sent goes to it.
 * Those signed in do. Someone signed out everywhere keeps receiving on the
 * device used last, which gets it all when they come back, as any messenger
 * does: a message can always be sent. A removed device receives nothing.
 */
export const RECEIVES = `${usable('d')}
     AND (EXISTS (SELECT 1 FROM device_sessions s
                   WHERE s.device_id = d.id AND ${LIVE})
       OR d.id = (
         SELECT s.device_id FROM device_sessions s
           JOIN user_devices o ON o.id = s.device_id AND ${usable('o')}
          WHERE o.user_id = d.user_id
            AND NOT EXISTS (
              SELECT 1 FROM device_sessions s
                JOIN user_devices k ON k.id = s.device_id AND ${usable('k')}
               WHERE k.user_id = d.user_id AND ${LIVE})
          ORDER BY s.created_at DESC, s.device_id LIMIT 1))`;

/**
 * Devices that receive what a conversation sends, of its members. Narrow it
 * with a condition on `m.chat_id`.
 */
export const RECEIVING_DEVICES = `
    FROM chat_members m
    JOIN users u ON u.id = m.user_id AND u.status = 'active'
    JOIN user_devices d ON d.user_id = m.user_id
   WHERE m.left_at IS NULL AND ${RECEIVES}`;
