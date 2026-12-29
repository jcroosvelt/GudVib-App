/**
 * Devices that receive what a conversation sends: signed in, with published
 * keys, of its members. Narrow it with a condition on `m.chat_id`.
 */
export const RECEIVING_DEVICES = `
    FROM chat_members m
    JOIN users u ON u.id = m.user_id AND u.status = 'active'
    JOIN user_devices d ON d.user_id = m.user_id
   WHERE m.left_at IS NULL AND d.status <> 'revoked'
     AND d.identity_public_key IS NOT NULL
     AND EXISTS (SELECT 1 FROM device_sessions s
                  WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`;
