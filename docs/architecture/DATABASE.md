# Base de données

> Fichier généré par `pnpm docs:db` (services/api) depuis la base migrée. Ne pas modifier à la main.

73 tables. Source de vérité : `services/api/migrations/`. Contrôle d'accès : voir
[ARCHITECTURE.md](ARCHITECTURE.md#accès-aux-données). Rétention : voir
[DATA_RETENTION.md](../privacy/DATA_RETENTION.md).

## Diagramme entité-relation

```mermaid
erDiagram
  users ||--o{ auth_identities : user_id
  users ||--o{ user_profiles : user_id
  users ||--o{ username_history : user_id
  users ||--o{ user_privacy_settings : user_id
  users ||--o{ user_blocks : blocker_id
  users ||--o{ user_blocks : blocked_id
  users ||--o{ user_reports : reporter_id
  users ||--o{ user_reports : reported_id
  users ||--o{ user_devices : user_id
  users ||--o{ device_sessions : user_id
  user_devices ||--o{ device_sessions : device_id
  user_devices ||--o{ device_key_bundles : device_id
  users ||--o{ key_transparency_records : user_id
  user_devices ||--o{ key_transparency_records : device_id
  users ||--o{ account_recovery_options : user_id
  chats ||--o{ chat_members : chat_id
  users ||--o{ chat_members : user_id
  chats ||--o{ chat_invitations : chat_id
  users ||--o{ chat_invitations : inviter_id
  users ||--o{ chat_invitations : invitee_id
  chats ||--o{ message_envelopes : chat_id
  user_devices ||--o{ message_envelopes : sender_device_id
  user_devices ||--o{ message_envelopes : recipient_device_id
  envelope_payloads ||--o{ message_envelopes : payload_id
  message_envelopes ||--o{ message_delivery_receipts : envelope_id
  user_devices ||--o{ message_delivery_receipts : device_id
  message_envelopes ||--o{ message_read_receipts : envelope_id
  users ||--o{ message_read_receipts : user_id
  message_envelopes ||--o{ message_reactions : envelope_id
  users ||--o{ message_reactions : user_id
  chats ||--o{ message_edits_deletes : chat_id
  user_devices ||--o{ message_edits_deletes : actor_device_id
  users ||--o{ attachment_uploads : user_id
  chats ||--o{ message_attachments : chat_id
  users ||--o{ message_attachments : uploader_id
  chats ||--o{ group_metadata : chat_id
  chats ||--o{ group_roles_permissions : chat_id
  chats ||--o{ group_key_epochs : chat_id
  chats ||--o{ group_change_events : chat_id
  users ||--o{ group_change_events : actor_id
  users ||--o{ group_change_events : target_user_id
  users ||--o{ stories : owner_id
  stories ||--o{ story_media : story_id
  stories ||--o{ story_audience : story_id
  users ||--o{ story_audience : user_id
  stories ||--o{ story_views : story_id
  users ||--o{ story_views : viewer_id
  stories ||--o{ story_reactions : story_id
  users ||--o{ story_reactions : user_id
  chats ||--o{ call_sessions : chat_id
  users ||--o{ call_sessions : initiator_id
  call_sessions ||--o{ call_participants : call_id
  users ||--o{ call_participants : user_id
  user_devices ||--o{ call_participants : device_id
  call_sessions ||--o{ call_signaling_events : call_id
  user_devices ||--o{ call_signaling_events : sender_device_id
  user_devices ||--o{ call_signaling_events : recipient_device_id
  user_devices ||--o{ push_tokens : device_id
  users ||--o{ notification_preferences : user_id
  user_devices ||--o{ user_presence : device_id
  chats ||--o{ typing_indicators : chat_id
  user_devices ||--o{ typing_indicators : device_id
  user_devices ||--o{ sync_cursors : device_id
  chats ||--o{ sync_cursors : chat_id
  users ||--o{ security_events : user_id
  users ||--o{ user_export_jobs : user_id
  users ||--o{ abuse_limits : user_id
  users ||--o{ meetings : host_id
  users ||--o{ user_avatars : user_id
  users ||--o{ user_details : user_id
  users ||--o{ user_contacts : owner_id
  users ||--o{ user_contacts : contact_id
  users ||--o{ support_requests : user_id
  users ||--o{ channels : owner_id
  channels ||--o{ channel_members : channel_id
  users ||--o{ channel_members : user_id
  channels ||--o{ channel_posts : channel_id
  users ||--o{ channel_posts : author_id
  users ||--o{ channel_posts : recipient_id
  channel_posts ||--o{ channel_post_views : post_id
  users ||--o{ channel_post_views : user_id
  channel_posts ||--o{ channel_post_reactions : post_id
  users ||--o{ channel_post_reactions : user_id
  channel_posts ||--o{ channel_comments : post_id
  users ||--o{ channel_comments : author_id
  channel_comments ||--o{ channel_comments : reply_to
  channels ||--o{ channel_reports : channel_id
  channel_posts ||--o{ channel_reports : post_id
  users ||--o{ channel_reports : reporter_id
  attachment_uploads ||--o{ attachment_deliveries : object_key
  user_devices ||--o{ attachment_deliveries : device_id
  users ||--o{ lives : host_id
  user_devices ||--o{ lives : device_id
  users ||--o{ premium_orders : user_id
  gift_codes ||--o{ gift_redemptions : gift_id
  users ||--o{ gift_redemptions : user_id
  users ||--o{ phonebook_entries : user_id
  users ||--o{ nearby_positions : user_id
  channel_posts ||--o{ app_releases : post_id
  users ||--o{ app_releases : created_by
```

## Dictionnaire des données

### users

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| status | text | non | `'active'::text` |  |
| security_version | integer | non | `1` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| premium_until | timestamp with time zone | oui |  |  |
| is_admin | boolean | non | `false` |  |
| last_seen_at | timestamp with time zone | oui |  |  |
| premium_warned_for | timestamp with time zone | oui |  |  |

### auth_identities

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| provider | text | non |  |  |
| provider_subject | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| email_hash | text | oui |  |  |

### user_profiles

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| display_name | text | non |  |  |
| username_normalized | text | non |  |  |
| avatar_object_key | text | oui |  |  |
| bio | text | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| name_color | smallint | non | `0` |  |

### username_history

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | oui |  | users (SET NULL) |
| username_normalized | text | non |  |  |
| reserved_until | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### user_privacy_settings

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| discoverable_by | text | non | `'everyone'::text` |  |
| invitable_by | text | non | `'everyone'::text` |  |
| avatar_visibility | text | non | `'everyone'::text` |  |
| bio_visibility | text | non | `'contacts'::text` |  |
| presence_visibility | text | non | `'contacts'::text` |  |
| story_visibility | text | non | `'contacts'::text` |  |
| read_receipts_enabled | boolean | non | `true` |  |
| typing_enabled | boolean | non | `true` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| profile_capture_enabled | boolean | non | `true` |  |

### user_blocks

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| blocker_id | uuid | non |  | users (CASCADE) |
| blocked_id | uuid | non |  | users (CASCADE) |
| scope | text | non | `'all'::text` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### user_reports

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| reporter_id | uuid | oui |  | users (SET NULL) |
| reported_id | uuid | oui |  | users (SET NULL) |
| reason_code | text | non |  |  |
| details | text | oui |  |  |
| status | text | non | `'open'::text` |  |
| expires_at | timestamp with time zone | non | `(now() + '365 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### user_devices

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| platform | text | non |  |  |
| display_name | text | oui |  |  |
| identity_public_key | bytea | oui |  |  |
| status | text | non | `'pending'::text` |  |
| last_active_on | date | oui |  |  |
| revoked_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| secret_hash | bytea | oui |  |  |
| online_until | timestamp with time zone | oui |  |  |

### device_sessions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| device_id | uuid | non |  | user_devices (CASCADE) |
| family_id | uuid | non |  |  |
| refresh_token_hash | bytea | non |  |  |
| rotated_at | timestamp with time zone | oui |  |  |
| revoked_at | timestamp with time zone | oui |  |  |
| expires_at | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### device_key_bundles

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| device_id | uuid | non |  | user_devices (CASCADE) |
| kind | text | non |  |  |
| key_id | bigint | non |  |  |
| public_data | bytea | non |  |  |
| signature | bytea | oui |  |  |
| consumed_at | timestamp with time zone | oui |  |  |
| expires_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### key_transparency_records

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| device_id | uuid | oui |  | user_devices (SET NULL) |
| sequence | bigint | non |  |  |
| change_type | text | non |  |  |
| key_hash | bytea | non |  |  |
| previous_hash | bytea | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### account_recovery_options

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| method | text | non |  |  |
| verifier_hash | bytea | oui |  |  |
| encrypted_payload | bytea | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| salt | bytea | oui |  |  |
| failures | integer | non | `0` |  |
| lockouts | integer | non | `0` |  |
| locked_until | timestamp with time zone | oui |  |  |
| reset_after | timestamp with time zone | oui |  |  |
| object_key | uuid | oui |  |  |

### chats

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| kind | text | non |  |  |
| direct_key | bytea | oui |  |  |
| disappearing_seconds | integer | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| owner_anonymous | boolean | non | `false` |  |

### chat_members

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| role | text | non | `'member'::text` |  |
| joined_at | timestamp with time zone | non | `now()` |  |
| left_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### chat_invitations

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| inviter_id | uuid | non |  | users (CASCADE) |
| invitee_id | uuid | non |  | users (CASCADE) |
| status | text | non | `'pending'::text` |  |
| expires_at | timestamp with time zone | non | `(now() + '7 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### message_envelopes

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| sender_device_id | uuid | oui |  | user_devices (SET NULL) |
| recipient_device_id | uuid | oui |  | user_devices (CASCADE) |
| client_message_id | uuid | non |  |  |
| protocol_version | smallint | non |  |  |
| ciphertext | bytea | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| kind | text | non | `'message'::text` |  |
| seq | bigint | non |  |  |
| payload_id | uuid | oui |  | envelope_payloads (CASCADE) |
| notifies | boolean | non | `false` |  |

### message_delivery_receipts

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| envelope_id | uuid | non |  | message_envelopes (CASCADE) |
| device_id | uuid | non |  | user_devices (CASCADE) |
| delivered_at | timestamp with time zone | non | `now()` |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### message_read_receipts

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| envelope_id | uuid | non |  | message_envelopes (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| read_at | timestamp with time zone | non | `now()` |  |
| expires_at | timestamp with time zone | non | `(now() + '7 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### message_reactions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| envelope_id | uuid | non |  | message_envelopes (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| encrypted_reaction | bytea | non |  |  |
| removed_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### message_edits_deletes

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| target_message_id | uuid | non |  |  |
| actor_device_id | uuid | oui |  | user_devices (SET NULL) |
| action | text | non |  |  |
| version | integer | non |  |  |
| ciphertext | bytea | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### attachment_uploads

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| object_key | text | non |  |  |
| byte_size | bigint | non |  |  |
| status | text | non | `'pending'::text` |  |
| expires_at | timestamp with time zone | non | `(now() + '01:00:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| keep_seconds | integer | non | `2592000` |  |
| awaiting_devices | boolean | non | `false` |  |

### message_attachments

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| uploader_id | uuid | oui |  | users (SET NULL) |
| object_key | text | non |  |  |
| byte_size | bigint | non |  |  |
| digest_sha256 | bytea | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### group_metadata

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| encrypted_metadata | bytea | non |  |  |
| version | integer | non | `1` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### group_roles_permissions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| role | text | non |  |  |
| permission | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### group_key_epochs

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| epoch | bigint | non |  |  |
| state | text | non | `'active'::text` |  |
| commit_message | bytea | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### group_change_events

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| actor_id | uuid | oui |  | users (SET NULL) |
| target_user_id | uuid | oui |  | users (SET NULL) |
| change_type | text | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '90 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### stories

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| owner_id | uuid | non |  | users (CASCADE) |
| encrypted_manifest | bytea | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '24:00:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### story_media

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| story_id | uuid | non |  | stories (CASCADE) |
| object_key | text | non |  |  |
| byte_size | bigint | non |  |  |
| digest_sha256 | bytea | non |  |  |
| duration_ms | integer | oui |  |  |
| expires_at | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### story_audience

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| story_id | uuid | non |  | stories (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| rule | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### story_views

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| story_id | uuid | non |  | stories (CASCADE) |
| viewer_id | uuid | non |  | users (CASCADE) |
| expires_at | timestamp with time zone | non | `(now() + '48:00:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### story_reactions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| story_id | uuid | non |  | stories (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| encrypted_reaction | bytea | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### call_sessions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| initiator_id | uuid | oui |  | users (SET NULL) |
| media | text | non |  |  |
| state | text | non | `'ringing'::text` |  |
| answered_at | timestamp with time zone | oui |  |  |
| ended_at | timestamp with time zone | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### call_participants

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| call_id | uuid | non |  | call_sessions (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| device_id | uuid | oui |  | user_devices (SET NULL) |
| role | text | non |  |  |
| state | text | non | `'invited'::text` |  |
| joined_at | timestamp with time zone | oui |  |  |
| left_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### call_signaling_events

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| call_id | uuid | non |  | call_sessions (CASCADE) |
| sender_device_id | uuid | oui |  | user_devices (CASCADE) |
| recipient_device_id | uuid | oui |  | user_devices (CASCADE) |
| encrypted_payload | bytea | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '00:02:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### push_tokens

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| device_id | uuid | non |  | user_devices (CASCADE) |
| provider | text | non |  |  |
| token | text | non |  |  |
| revoked_at | timestamp with time zone | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '90 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| language | text | non | `'fr'::text` |  |
| notify_direct | boolean | non | `true` |  |
| notify_groups | boolean | non | `true` |  |
| muted_chats | uuid[] | non | `'{}'::uuid[]` |  |
| tone_direct | integer | oui |  |  |
| tone_groups | integer | oui |  |  |
| ringtone | integer | oui |  |  |
| notify_channels | boolean | non | `false` |  |
| notify_statuses | boolean | non | `false` |  |
| notify_reactions | boolean | non | `false` |  |
| notify_joined | boolean | non | `false` |  |
| notify_requests | boolean | oui |  |  |
| notify_pinned | boolean | non | `false` |  |
| muted_statuses | uuid[] | non | `'{}'::uuid[]` |  |
| rich | boolean | non | `false` |  |

### notification_preferences

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| show_preview | boolean | non | `false` |  |
| messages | boolean | non | `true` |  |
| groups | boolean | non | `true` |  |
| stories | boolean | non | `false` |  |
| calls | boolean | non | `true` |  |
| muted_until | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### user_presence

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| device_id | uuid | non |  | user_devices (CASCADE) |
| expires_at | timestamp with time zone | non | `(now() + '00:01:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### typing_indicators

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| chat_id | uuid | non |  | chats (CASCADE) |
| device_id | uuid | non |  | user_devices (CASCADE) |
| expires_at | timestamp with time zone | non | `(now() + '00:00:10'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### sync_cursors

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| device_id | uuid | non |  | user_devices (CASCADE) |
| chat_id | uuid | non |  | chats (CASCADE) |
| last_envelope_id | uuid | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### rate_limit_counters

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| key_hash | bytea | non |  |  |
| window_start | timestamp with time zone | non |  |  |
| hits | integer | non | `1` |  |
| expires_at | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### security_events

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | oui |  | users (CASCADE) |
| event_code | text | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '90 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### admin_audit_logs

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| admin_ref | text | non |  |  |
| action_code | text | non |  |  |
| target_id | uuid | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '365 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### data_deletion_jobs

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  |  |
| status | text | non | `'scheduled'::text` |  |
| scheduled_at | timestamp with time zone | non |  |  |
| completed_at | timestamp with time zone | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '90 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### user_export_jobs

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| status | text | non | `'pending'::text` |  |
| object_key | text | oui |  |  |
| expires_at | timestamp with time zone | non | `(now() + '7 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### feature_flags

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| key | text | non |  |  |
| enabled | boolean | non | `false` |  |
| rollout_percent | smallint | non | `0` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### app_versions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| platform | text | non |  |  |
| minimum_version | text | non |  |  |
| latest_version | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |

### service_health_events

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| component | text | non |  |  |
| event_code | text | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '14 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### abuse_limits

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| restriction | text | non |  |  |
| reason_code | text | non |  |  |
| expires_at | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### meetings

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| code | text | non |  |  |
| host_id | uuid | non |  | users (CASCADE) |
| removed | uuid[] | non | `'{}'::uuid[]` |  |
| expires_at | timestamp with time zone | non | `(now() + '24:00:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### user_avatars

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| image | bytea | non |  |  |
| version | integer | non | `1` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### user_details

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| first_name | text | oui |  |  |
| last_name | text | oui |  |  |
| birth_date | date | oui |  |  |
| contact_email | text | oui |  |  |
| city | text | oui |  |  |
| situation | text | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| phone_hash | text | oui |  |  |
| phone_end | text | oui |  |  |

### user_contacts

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| owner_id | uuid | non |  | users (CASCADE) |
| contact_id | uuid | non |  | users (CASCADE) |
| created_at | timestamp with time zone | non | `now()` |  |
| accepted_at | timestamp with time zone | oui |  |  |

### support_requests

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| category | text | non |  |  |
| details | text | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '180 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### channels

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| owner_id | uuid | oui |  | users (CASCADE) |
| handle | text | oui |  |  |
| invite_code | text | non |  |  |
| name | text | non |  |  |
| description | text | non | `''::text` |  |
| comments_enabled | boolean | non | `true` |  |
| reactions_enabled | boolean | non | `true` |  |
| forwarding_allowed | boolean | non | `true` |  |
| verified | boolean | non | `false` |  |
| suspended | boolean | non | `false` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| kind | text | non | `'channel'::text` |  |
| official | text | oui |  |  |
| photo | text | non | `''::text` |  |
| adult | boolean | non | `false` |  |
| owner_anonymous | boolean | non | `false` |  |

### channel_members

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| channel_id | uuid | non |  | channels (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| role | text | non | `'subscriber'::text` |  |
| muted | boolean | non | `false` |  |
| read_at | timestamp with time zone | non | `now()` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### channel_posts

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| channel_id | uuid | non |  | channels (CASCADE) |
| author_id | uuid | oui |  | users (SET NULL) |
| public_text | text | non |  |  |
| signed | boolean | non | `false` |  |
| comments_enabled | boolean | non | `true` |  |
| pinned | boolean | non | `false` |  |
| publish_at | timestamp with time zone | non | `now()` |  |
| edited_at | timestamp with time zone | oui |  |  |
| view_count | integer | non | `0` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| link_preview | jsonb | oui |  |  |
| media | jsonb | oui |  |  |
| media_id | uuid | oui |  |  |
| status_until | timestamp with time zone | oui |  |  |
| status_style | jsonb | oui |  |  |
| recipient_id | uuid | oui |  | users (CASCADE) |

### channel_post_views

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| post_id | uuid | non |  | channel_posts (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| created_at | timestamp with time zone | non | `now()` |  |

### channel_post_reactions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| post_id | uuid | non |  | channel_posts (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| emoji | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### channel_comments

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| post_id | uuid | non |  | channel_posts (CASCADE) |
| author_id | uuid | non |  | users (CASCADE) |
| reply_to | uuid | oui |  | channel_comments (SET NULL) |
| public_text | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### channel_reports

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| channel_id | uuid | non |  | channels (CASCADE) |
| post_id | uuid | oui |  | channel_posts (SET NULL) |
| reporter_id | uuid | non |  | users (CASCADE) |
| reason_code | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| status | text | non | `'open'::text` |  |

### envelope_payloads

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| ciphertext | bytea | non |  |  |
| expires_at | timestamp with time zone | non | `(now() + '30 days'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### attachment_deliveries

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| object_key | text | non |  | attachment_uploads (CASCADE) |
| device_id | uuid | non |  | user_devices (CASCADE) |
| created_at | timestamp with time zone | non | `now()` |  |

### lives

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| host_id | uuid | non |  | users (CASCADE) |
| device_id | uuid | non |  | user_devices (CASCADE) |
| video | boolean | non |  |  |
| audience | uuid[] | non | `'{}'::uuid[]` |  |
| seen_at | timestamp with time zone | non | `now()` |  |
| expires_at | timestamp with time zone | non | `(now() + '06:00:00'::interval)` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### premium_plans

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| code | text | non |  |  |
| months | integer | non |  |  |
| amount_htg | integer | oui |  |  |
| active | boolean | non | `true` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| amount_usd_cents | integer | oui |  |  |

### premium_orders

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| reference | text | non |  |  |
| months | integer | non |  |  |
| amount_htg | integer | non |  |  |
| method | text | non |  |  |
| status | text | non | `'pending'::text` |  |
| checked_at | timestamp with time zone | oui |  |  |
| paid_at | timestamp with time zone | oui |  |  |
| created_at | timestamp with time zone | non | `now()` |  |
| amount_usd_cents | integer | oui |  |  |
| provider_amount | numeric | oui |  |  |

### platform_admins

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| digest | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### platform_settings

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| registrations_open | boolean | non | `true` |  |
| lives_enabled | boolean | non | `true` |  |
| meetings_enabled | boolean | non | `true` |  |
| payments_open | boolean | non | `true` |  |
| created_at | timestamp with time zone | non | `now()` |  |
| updated_at | timestamp with time zone | non | `now()` |  |
| htg_per_usd | numeric(8,2) | oui |  |  |

### announcements

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| title | text | non |  |  |
| notice | text | non |  |  |
| ends_at | timestamp with time zone | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### gift_codes

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| code | text | non |  |  |
| months | integer | non |  |  |
| uses | integer | non |  |  |
| used | integer | non | `0` |  |
| note | text | non | `''::text` |  |
| active | boolean | non | `true` |  |
| created_at | timestamp with time zone | non | `now()` |  |

### gift_redemptions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| gift_id | uuid | non |  | gift_codes (CASCADE) |
| user_id | uuid | non |  | users (CASCADE) |
| created_at | timestamp with time zone | non | `now()` |  |

### phonebook_entries

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| phone_hash | text | non |  |  |
| created_at | timestamp with time zone | non | `now()` |  |

### nearby_positions

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| user_id | uuid | non |  | users (CASCADE) |
| created_at | timestamp with time zone | non | `now()` |  |
| latitude | double precision | non |  |  |
| longitude | double precision | non |  |  |
| expires_at | timestamp with time zone | non |  |  |

### app_releases

| Colonne | Type | Nul | Défaut | Référence |
|---|---|---|---|---|
| id | uuid | non | `gen_random_uuid()` |  |
| version | text | non |  |  |
| build | integer | non |  |  |
| byte_size | bigint | non |  |  |
| sha256 | text | non |  |  |
| notes | text | non | `''::text` |  |
| url | text | oui |  |  |
| status | text | non | `'uploading'::text` |  |
| post_id | uuid | oui |  | channel_posts (SET NULL) |
| created_by | uuid | oui |  | users (SET NULL) |
| created_at | timestamp with time zone | non | `now()` |  |
| object_key | uuid | non | `gen_random_uuid()` |  |
