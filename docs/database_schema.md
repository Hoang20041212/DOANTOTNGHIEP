# Lume database schema — Phase 7

This is a MySQL design contract, not Laravel migration code. All primary and
foreign IDs are `CHAR(26)` ULIDs. Money is stored as integer VND (`BIGINT
UNSIGNED`), never floating point. Timestamps are UTC and exposed as ISO 8601.

## Tables and columns

Common timestamp columns are `created_at` and `updated_at` unless noted.

| Table | Core columns and constraints |
| --- | --- |
| `users` | `id`, `username` unique, `email` unique, `display_name`, `avatar_url` nullable, `bio` nullable, `cover_url` nullable, `location` nullable, `website` nullable, `is_verified` boolean, `account_status`, timestamps, `deleted_at` nullable |
| `follows` | `follower_id`, `following_id`, `created_at`; composite PK/unique; check follower differs from following |
| `posts` | `id`, `author_id`, `content` text nullable, `visibility`, `like_count`, `comment_count`, `share_count`, timestamps, `deleted_at` nullable |
| `post_media` | `id`, `user_id` nullable for legacy seed data, `post_id` nullable, `type`, `provider`, `public_id`, `url`, `thumbnail_url` nullable, `width`, `height`, `duration`, `mime_type`, `size`, `status`, `sort_order`, timestamps |
| `post_likes` | `post_id`, `user_id`, `created_at`; composite PK |
| `saved_posts` | `user_id`, `post_id`, `created_at`; composite PK |
| `comments` | `id`, `post_id`, `user_id`, `parent_comment_id` nullable, `content`, `like_count`, timestamps, `deleted_at` nullable |
| `moments` | `id`, `user_id`, `media_id` nullable for legacy rows, `media_url`, `media_type`, `caption` nullable, `view_count`, `created_at`, `expires_at` |
| `conversations` | `id`, `type`, `direct_key` nullable unique implementation key, `last_message_id` nullable, timestamps |
| `conversation_members` | `conversation_id`, `user_id`, `joined_at`, `last_delivered_message_id` nullable, `last_read_message_id` nullable, `is_muted`; composite PK |
| `messages` | `id`, `conversation_id`, `sender_id`, `type`, `content` nullable, `media_id` nullable, `reply_to_message_id` nullable, timestamps, `deleted_at` nullable |
| `message_reactions` | `message_id`, `user_id`, `reaction`, `created_at`; unique `(message_id,user_id)` |
| `notifications` | `id`, `user_id`, `actor_id` nullable, `type`, `reference_type` nullable, `reference_id` nullable ULID, `title`, `body`, `is_read`, `created_at` |
| `shops` | `id`, `owner_user_id` unique, `name`, `slug` unique, `logo_url` nullable, `description` nullable, `rating` decimal(3,2), `status`, timestamps, `deleted_at` nullable |
| `product_categories` | `id`, `name`, `slug` unique, `icon` nullable, `sort_order`, `is_active`, timestamps |
| `products` | `id`, `shop_id`, `category_id`, `name`, `slug` unique, `description`, `price` integer VND, `original_price` nullable integer VND, `stock`, `sold_count`, `rating` decimal(3,2), `status`, timestamps, `deleted_at` nullable |
| `product_media` | `id`, `product_id`, `url`, `type`, `sort_order`, `created_at` |
| `product_favorites` | `user_id`, `product_id`, `created_at`; composite PK |
| `carts` | `id`, `user_id` unique, timestamps |
| `cart_items` | `id`, `cart_id`, `product_id`, `quantity`, timestamps; unique `(cart_id,product_id)`; selection is client-only |
| `addresses` | `id`, `user_id`, `receiver_name`, `phone`, `province`, `district`, `ward`, `address_line`, `is_default`, timestamps |
| `orders` | `id`, `user_id`, `order_code` unique, `status`, `subtotal`, `shipping_fee`, `discount_amount`, `total_amount`, `shipping_address_id`, `payment_method`, `payment_status`, timestamps |
| `order_items` | `id`, `order_id`, `product_id` nullable, `shop_id` nullable, `product_name`, `product_image`, `unit_price`, `quantity`, `total_price` |
| `payments` | `id`, `order_id`, `provider`, `transaction_id` nullable, `amount`, `status`, `created_at`, `paid_at` nullable; unique `(provider,transaction_id)` when present |
| `moderation_results` | `id`, `target_type`, `target_id`, `model`, `risk_score` decimal(5,4), `category`, `decision`, `reviewed_by` nullable, `created_at` |

`expires_at` for a Moment defaults logically to `created_at + 24 hours`. The
application/service sets it explicitly so expiry behavior is testable. Comments
support one reply level in product behavior; the self-reference exists for that
level, not unbounded recursive rendering.

The requested generic Media concept is represented by `post_media` and
`product_media` because their ownership and metadata differ. The upload endpoint
can return a temporary media ULID which is attached to the corresponding record
inside the create transaction. Audio is not accepted in Phase 7.

Phase 10 intentionally keeps the existing `post_media` table instead of adding a
second generic `media` table. Its `status` is one of `temporary`,
`attached_post`, `attached_moment`, `attached_profile`, or `orphaned`.
`provider + public_id` is unique and retained for eventual Cloudinary deletion.
Temporary/orphan rows are eligible for an age-based cleanup command in a later
phase; this phase records them reliably but does not delete them synchronously.
Phase 11 also uses `attached_message`; chat image messages reference the same
owned Cloudinary-backed `post_media` registry instead of duplicating uploads.
`direct_key` is the sorted pair of member ULIDs with a unique index, preventing
duplicate direct conversations under concurrent requests without `user1_id` or
`user2_id` columns.

## Enumerated values

| Domain | Allowed values |
| --- | --- |
| account status | `active`, `suspended`, `deleted` |
| post visibility | `public`, `followers`, `private` |
| media type | `image`, `video` |
| conversation type | `direct`, `group` (reserved) |
| message type | `text`, `image`, `system`, `file` (reserved) |
| message reaction | stable keys `heart`, `like`, `laugh`, `wow`; UI maps them to ❤️ 👍 😂 😮 |
| notification type | `post_like`, `post_comment`, `follow`, `message`, `order`, `shop`, `system` |
| notification reference | `post`, `conversation`, `order`, or null; never a Flutter route |
| shop status | `active`, `suspended`, `closed` |
| product status | `draft`, `active`, `out_of_stock`, `hidden` |
| order status | `pending`, `confirmed`, `processing`, `shipping`, `delivered`, `cancelled` |
| payment method/provider | `cod`, `momo`, `vnpay` |
| payment status | `pending`, `paid`, `failed`, `refunded` |
| moderation target | `post`, `comment`, `message`, `product` |
| moderation decision | `allow`, `review`, `block` |

Only values already required by planned features are specified. Database enums
may be check constraints or validated strings; the API strings are stable.

## Relationships

### Social ERD

```mermaid
erDiagram
    USERS ||--o{ POSTS : creates
    USERS ||--o{ COMMENTS : writes
    USERS ||--o{ MOMENTS : publishes
    USERS ||--o{ FOLLOWS : follower
    USERS ||--o{ FOLLOWS : following
    POSTS ||--o{ POST_MEDIA : contains
    POSTS ||--o{ COMMENTS : receives
    COMMENTS o|--o{ COMMENTS : replies
    USERS ||--o{ POST_LIKES : likes
    POSTS ||--o{ POST_LIKES : receives
    USERS ||--o{ SAVED_POSTS : saves
    POSTS ||--o{ SAVED_POSTS : saved
    USERS ||--o{ NOTIFICATIONS : receives
```

### Chat ERD

```mermaid
erDiagram
    USERS ||--o{ CONVERSATION_MEMBERS : joins
    CONVERSATIONS ||--o{ CONVERSATION_MEMBERS : has
    CONVERSATIONS ||--o{ MESSAGES : contains
    USERS ||--o{ MESSAGES : sends
    MESSAGES o|--o{ MESSAGES : replies
    MESSAGES ||--o{ MESSAGE_REACTIONS : receives
    USERS ||--o{ MESSAGE_REACTIONS : adds
```

### Commerce ERD

```mermaid
erDiagram
    USERS ||--o| SHOPS : owns
    SHOPS ||--o{ PRODUCTS : lists
    PRODUCT_CATEGORIES ||--o{ PRODUCTS : classifies
    PRODUCTS ||--o{ PRODUCT_MEDIA : has
    USERS ||--o{ PRODUCT_FAVORITES : favorites
    PRODUCTS ||--o{ PRODUCT_FAVORITES : receives
    USERS ||--|| CARTS : owns
    CARTS ||--o{ CART_ITEMS : contains
    PRODUCTS ||--o{ CART_ITEMS : referenced_by
    USERS ||--o{ ADDRESSES : has
    USERS ||--o{ ORDERS : places
    ADDRESSES ||--o{ ORDERS : ships_to
    ORDERS ||--|{ ORDER_ITEMS : snapshots
    ORDERS ||--o{ PAYMENTS : paid_by
```

## Index strategy

Required indexes, beyond primary keys:

- `users(username)` unique; `users(email)` unique.
- `follows(follower_id, following_id)` unique and reverse lookup
  `follows(following_id, created_at)`.
- `posts(author_id, created_at)` and `posts(created_at)` for profile/feed scans.
- `comments(post_id, created_at)`, `comments(user_id)`, and
  `comments(parent_comment_id)`.
- `moments(user_id, expires_at)` and `moments(expires_at)`.
- `conversation_members(conversation_id,user_id)` unique and
  `(user_id,conversation_id)` for a user's inbox.
- `messages(conversation_id, created_at, id)` for cursor history and
  `messages(sender_id)`.
- `notifications(user_id, is_read, created_at)`.
- `shops(owner_user_id)` unique and `shops(slug)` unique.
- `products(shop_id, status, created_at)`, `products(category_id,status)`, and
  `products(slug)` unique. Full-text search can be evaluated with real data.
- `cart_items(cart_id,product_id)` unique.
- `orders(user_id, created_at)` and `orders(order_code)` unique.
- `payments(order_id)` and nullable unique `(provider,transaction_id)`.
- `moderation_results(target_type,target_id,created_at)`.

No speculative indexes are added until query plans and production-shaped data
justify them.

## Soft delete and foreign-key policy

Soft delete applies to `users`, `posts`, `comments`, `messages`, `products`, and
`shops`. These rows are business/history records and are not physically removed
through ordinary user actions. Unique usernames/emails for deleted accounts need
an explicit retention/reuse policy before implementation.

Pivot/owned ephemeral rows (`follows`, likes, saved posts, favorites,
conversation memberships, reactions, media, and cart items) may cascade when
their owning aggregate is physically purged by an audited retention job. User
deletion never automatically destroys posts, orders, messages, or payments.
Those FKs use restrict/no-action while the User is soft-deleted or anonymized.

- Deleting a Post in product behavior soft-deletes it; eventual purge cascades
  post media, likes, saves, and comments.
- `comments.parent_comment_id` and message reply references use `SET NULL` on
  physical purge.
- `conversations.last_message_id` plus member delivery/read cursors use
  `SET NULL`; messages still belong to their conversation.
- Product deletion is soft. Historical `order_items.product_id` and `shop_id`
  may become null on an authorized purge because snapshot columns remain.
- Address deletion is restricted while referenced by an Order. A later backend
  may additionally snapshot the full delivery address for immutable history.
- Polymorphic notification and moderation references are validated in service
  code because a single SQL foreign key cannot target multiple tables.

## Phase 11.5 group chat additions

`conversations` adds nullable `name varchar(80)`, `description text`, `avatar_url text`, `avatar_media_id` (FK to `post_media`, null on delete), and `created_by` (FK to users, null on delete). These columns remain null for direct conversations.

`conversation_members.role varchar(20)` defaults to `member` and is indexed. Group application invariants permit only `owner`, `admin`, and `member`, with exactly one owner. Existing message, reply, reaction, media, read/delivery cursor, and unread-query structures are reused. The selected group limit is 50 members.

## Phase 12 implemented commerce tables

The additive `2026_08_25_000001_create_commerce_tables` migration creates
`shops`, `product_categories`, `products`, `product_media`,
`product_favorites`, `carts`, `cart_items`, `addresses`, `orders`,
`order_items`, and `payments`. Every entity ID is ULID. Money columns are
unsigned integers; Shop and Product use soft deletes.

Orders additionally store `shipping_method` and a JSON
`shipping_address_snapshot`. This deliberately preserves fulfillment data if an
Address is edited/deleted later. Product/Shop foreign keys in OrderItem are
nullable on physical purge, while snapshot columns remain authoritative.

## Phase 14 notification tables

`notifications` uses a ULID primary key, FK `user_id`, nullable FK `actor_id`,
stable `type`, nullable polymorphic `reference_type/reference_id`, presentation
`title/body`, nullable JSON `data`, persisted `is_read/read_at`, and timestamps.
Indexes serve owner cursor history, unread counts, and event deduplication.

`device_tokens` uses a ULID primary key and owner FK. The raw FCM token is kept
for delivery while unique SHA-256 `token_hash` makes long-token uniqueness
portable across MySQL index limits. It also stores platform, optional device
name, `last_used_at`, and timestamps. User deletion cascades both tables;
actor deletion nulls historical notification actors.

## Phase 15 payment migration

`2026_08_25_000005_upgrade_payments_for_gateways` changes Payment from Order
1→1 to Order 1→N. `payments` contains `provider_transaction_id` (unique,
nullable), `provider_request_id` (unique, nullable), server-derived `amount`,
stable `status`, nullable `payment_url`, sanitized JSON `raw_response`, and
`paid_at`, `failed_at`, `expires_at`. `orders.payment_status` is the aggregate
summary while Payment rows remain the transaction-attempt source of truth.
