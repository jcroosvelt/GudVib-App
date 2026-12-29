/** True when [a] and [b] (SQL expressions) accepted to communicate. */
export const CONNECTED = (a: string, b: string): string => `EXISTS (
  SELECT 1 FROM user_contacts k
   WHERE k.accepted_at IS NOT NULL
     AND ((k.owner_id = ${a} AND k.contact_id = ${b})
       OR (k.owner_id = ${b} AND k.contact_id = ${a})))`;
