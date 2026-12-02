# Lume chat domain — Phase 11

## Source of truth

MySQL and the REST API are authoritative. Reverb carries low-latency delivery
only; a client can send through REST while Reverb is unavailable and sees the
persisted message after refresh/reconnect.

## Aggregate and invariants

- A direct conversation owns two `conversation_members`; it never stores
  `user1_id`/`user2_id`.
- A normalized, unique `direct_key` makes creation race-safe and returns the
  existing conversation for the same pair.
- Messages are ULIDs, soft-delete, and may reference one same-conversation
  reply target and one owned temporary image media row.
- A user has at most one reaction per message. Stable keys are `heart`, `like`,
  `laugh`, and `wow`; Flutter maps these to emoji.
- Delivery and read state are monotonic membership cursors:
  `last_delivered_message_id` means the recipient app received the message or
  loaded its notification, while `last_read_message_id` changes only after the
  conversation is opened. Read always implies delivered. `unread_count` is
  computed and never maintained as a mutable counter.

## Realtime protocol

Laravel Reverb implements the Pusher protocol. Message, reaction, delete,
delivery, and read events use `private-conversation.{conversationId}` and require bearer auth
at `/api/v1/broadcasting/auth`. Membership is checked again by Laravel channel
authorization. Presence uses `presence-chat.presence`; typing uses throttled
client events and is never stored.

Flutter reconnects with exponential backoff (1–30 seconds), resubscribes the
selected conversation, refreshes REST state, and deduplicates by conversation
and message ID. HTTP response plus WebSocket echo therefore cannot create a
second bubble.

## Known Phase 11 limits

Only direct chat is implemented. Message search is local to loaded cursor pages.
Mute is present in the membership schema but the current switch is local UI;
block remains a placeholder. Group chat, files, calls, voice, E2EE, FCM, and
server full-text search are outside Phase 11.

## Phase 11.5 group chat

Direct and group chat are production features over the same Conversation aggregate. A group has nullable `name`, `description`, `avatar_url`, `avatar_media_id`, and `created_by` metadata. Membership role is `owner`, `admin`, or `member`; the creator is always owner and groups are limited to 50 members.

Owner/admin can rename, change the avatar, and add ordinary members. Owner additionally promotes/demotes admins and transfers ownership; the old owner becomes admin. Admin cannot remove an owner or another admin. Owner must transfer ownership before leaving. Group deletion is intentionally deferred.

Every membership, role, or metadata transition creates a persisted `system` message and broadcasts the existing `message.sent` plus a compact `conversation.updated` event. Text, image, reply, reaction, deletion, delivery/read cursors, unread counts, and `private-conversation.{id}` authorization remain shared with direct chat. Typing is a non-persistent client event and supports multiple user IDs/names in Flutter.

## Realtime delivery and recovery

Chat events implement `ShouldBroadcastNow`; a queue worker is not required for message, reaction, delete, delivered/read, or conversation-update delivery. Development requires MySQL/MariaDB, the Laravel API, Reverb, and Flutter to run together. Flutter must receive the same public `REVERB_APP_KEY` as `WS_APP_KEY`; the app key is not the Reverb secret.

Flutter subscribes every conversation currently loaded in the inbox, not only the open chat. A `message.sent` frame updates exactly one message and conversation, increments unread only for a new ID in an unopened chat, and notifies UI listeners. HTTP responses, WebSocket echoes, and reconnect REST recovery deduplicate by server message ULID. Reconnect re-authenticates private channels using the current bearer token, resubscribes the inbox, and REST-syncs the selected conversation to recover frames missed while offline. It does not poll.

Development connection/auth/subscription failures are exposed as connection state and `debugPrint` diagnostics without logging access tokens. Use `tool/run_lume_dev.ps1` to read the public Reverb key from `backend/.env` and launch all local processes with matching Dart defines.
