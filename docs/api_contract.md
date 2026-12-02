# Lume REST + realtime API contract — Phase 12

Status: design-only. Base prefix: `/api/v1`. JSON names are always
`snake_case`; Dart maps them to `camelCase`. All timestamps are ISO 8601 UTC,
for example `2026-08-23T14:30:00Z`. All IDs are 26-character ULID strings.

## Response envelope

Every JSON success response uses one envelope. A single resource:

```json
{"success":true,"data":{},"message":null}
```

A collection:

```json
{"success":true,"data":[],"meta":{"next_cursor":"01K...","has_more":true},"message":null}
```

`204 No Content` is the only successful response without a JSON envelope. Error
responses never masquerade as HTTP 200:

```json
{
  "success": false,
  "message": "Dữ liệu không hợp lệ",
  "code": "VALIDATION_ERROR",
  "errors": {"email": ["Email không hợp lệ"]}
}
```

Allowed stable error codes are `VALIDATION_ERROR`, `UNAUTHENTICATED`,
`FORBIDDEN`, `NOT_FOUND`, `CONFLICT`, `RATE_LIMITED`, and `SERVER_ERROR`.
Status mapping is 400 malformed/business request, 401 unauthenticated, 403
forbidden, 404 missing, 409 state conflict, 422 validation, 429 rate limited,
and 500 unexpected server error. Creation returns 201, normal reads/updates 200,
and successful delete/logout operations 204.

## Pagination

Cursor query: `?cursor=<opaque>&limit=20`. Cursor metadata:

```json
{"next_cursor":"opaque-or-null","has_more":true}
```

Cursor pagination is mandatory for Feed, comments, Explore, search/trending,
followers/following, conversations/messages, notifications, and public product
lists because data can change while scrolling. Cursors are opaque; clients do
not parse or manufacture them.

Page query: `?page=2&per_page=20`. Page metadata:

```json
{"current_page":2,"last_page":4,"per_page":20,"total":78,"has_more":true}
```

Orders use page pagination. Future seller/admin product and order management
also use pages because totals and deterministic navigation matter there.

## Authentication contract

Bearer access tokens authorize protected routes. Refresh tokens rotate on each
refresh and are revoked on logout. The exact Laravel token implementation is a
Phase 8 decision; response semantics remain stable.

| Method and path | Request | Success |
| --- | --- | --- |
| `POST /auth/register` | display name, username, email, password | 201 token bundle + `AuthUser` |
| `POST /auth/login` | identifier (email/username), password | 200 token bundle + `AuthUser` |
| `POST /auth/logout` | bearer token; optional refresh token | 204 |
| `POST /auth/refresh` | refresh token | 200 rotated token bundle |
| `GET /auth/me` | bearer token | 200 `AuthUser` |
| `POST /auth/forgot-password` | email | 200 generic acknowledgement |
| `POST /auth/reset-password` | token, email, password, password confirmation | 204 |

Register request:

```json
{
  "display_name": "Huy Hoang",
  "username": "huyhoang",
  "email": "demo@example.com",
  "password": "a-secret-password"
}
```

Login request is `{"identifier":"demo@example.com","password":"..."}`.
Token response data:

```json
{
  "token_type": "Bearer",
  "access_token": "...",
  "expires_in": 900,
  "refresh_token": "...",
  "user": {
    "id": "01K...",
    "username": "huyhoang",
    "email": "demo@example.com",
    "display_name": "Huy Hoang",
    "avatar_url": null
  }
}
```

Forgot-password always returns the same acknowledgement whether the email
exists, preventing account enumeration.

## Endpoint catalogue (56 endpoints)

Paths below are relative to `/api/v1`. Unless marked public, mutation endpoints
require authentication and ownership/authorization checks.

### Users and follows (7)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/users?q=...` | up to 30 `UserSummary` values for new conversation |
| GET | `/users/{id}` | `UserProfileDetail`; viewer-specific `is_following` |
| GET | `/users/{id}/posts?cursor=...` | cursor list of shared `Post`; backend filters visibility for the viewer |
| PATCH | `/me` | update allowed profile fields; returns detail |
| GET | `/users/{id}/followers` | cursor list of `UserSummary` |
| GET | `/users/{id}/following` | cursor list of `UserSummary` |
| POST | `/users/{id}/follow` | 201 relation result; conflict/self-follow rejected |
| DELETE | `/users/{id}/follow` | 204; idempotent if relation absent |

`PATCH /me` accepts `display_name`, `username`, `avatar_url`, `bio`, `cover_url`,
`location`, and `website`. Phase 8 adds validated unique username changes as
explicitly required; email changes still need a dedicated verified flow later.
There is no `toggleFollow` endpoint.

### Posts and comments (11)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/feed` | cursor list of `PostDetail` |
| POST | `/posts` | 201 created post |
| GET | `/posts/{id}` | post detail |
| PATCH | `/posts/{id}` | author-only content/visibility update |
| DELETE | `/posts/{id}` | 204 soft delete |
| POST | `/posts/{id}/like` | 201; idempotent relation |
| DELETE | `/posts/{id}/like` | 204 |
| POST | `/posts/{id}/save` | 201; idempotent relation |
| DELETE | `/posts/{id}/save` | 204 |
| GET | `/posts/{id}/comments` | cursor list, one reply level |
| POST | `/posts/{id}/comments` | 201 comment; optional parent ID |

Create Post request:

```json
{"content":"Một ngày đẹp trời","visibility":"public","media_ids":[]}
```

Comment request is `{"content":"Đẹp quá!","parent_comment_id":null}`. Content
may be empty only when at least one media ID is supplied. A media ID must belong
to the caller and be unattached. Current “share” behavior increments a server
counter/event; it does not create a repost entity or endpoint in Phase 7.

Post response (does not duplicate author/profile shapes):

```json
{
  "id": "01K...",
  "content": "Một ngày đẹp trời",
  "visibility": "public",
  "author": {
    "id": "01K...",
    "username": "minhanh.daily",
    "display_name": "Minh Anh",
    "avatar_url": "https://cdn.example/avatar.jpg",
    "is_verified": true
  },
  "media": [{"id":"01K...","type":"image","url":"https://cdn.example/post.jpg","thumbnail_url":null,"width":1200,"height":900,"duration":null}],
  "like_count": 1200,
  "comment_count": 86,
  "share_count": 24,
  "is_liked": false,
  "is_saved": false,
  "created_at": "2026-08-23T14:30:00Z",
  "updated_at": "2026-08-23T14:30:00Z"
}
```

### Explore and search (3)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/explore` | cursor mixed Explore DTOs |
| GET | `/trending` | cursor topics/aggregate DTOs |
| GET | `/search?q=dalat&type=all` | cursor results; type `all`, `users`, `posts`, `products` |

Explore DTOs contain a `type` discriminator and the smallest relevant summary;
they are not database entities.

### Chat (9 REST + broadcast auth)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/conversations` | cursor conversation summaries |
| POST | `/conversations` | 201 direct conversation from `member_ids` |
| GET | `/conversations/{id}/messages` | reverse-chronological cursor history |
| POST | `/conversations/{id}/messages` | 201 sent message |
| DELETE | `/messages/{id}` | 204 soft delete subject to policy |
| POST | `/messages/{id}/reactions` | 201 from stable reaction key |
| DELETE | `/messages/{id}/reactions/{reaction}` | 204 |
| POST | `/conversations/{id}/delivered` | 200 updated delivery cursor |
| POST | `/conversations/{id}/read` | 200 updated read cursor |

Create direct conversation: `{"type":"direct","member_ids":["01K..."]}`.
Send message:

```json
{"type":"text","content":"Xin chào","media_id":null,"reply_to_message_id":null}
```

Delivery request: `{"last_delivered_message_id":"01K..."}` is sent when the
recipient app receives the realtime message or loads it in the conversation
notification list. Read request: `{"last_read_message_id":"01K..."}` is sent
only when the conversation is opened. Both update membership
state; the backend does not write `seen=true` to each Message. Conversation list
contains `id`, `type`, member summaries, `last_message`, `unread_count`, and
the other member's delivery/read cursors; history is fetched separately.

Message response:

```json
{
  "id": "01K...",
  "conversation_id": "01K...",
  "sender": {"id":"01K...","display_name":"Minh Anh","avatar_url":"https://cdn.example/avatar.jpg"},
  "type": "text",
  "content": "Xin chào",
  "reply_to": null,
  "reactions": [{"reaction":"heart","count":2,"reacted_by_me":true}],
  "created_at": "2026-08-23T14:30:00Z",
  "updated_at": "2026-08-23T14:30:00Z"
}
```

REST supports history, fallback sending, and initial/reconnect sync. Phase 11
broadcasts `message.sent`, `message.reaction.updated`, `message.deleted`,
`conversation.delivered`, and `conversation.read` on private
`conversation.{id}` channels. Client events
`client-typing.started` / `client-typing.stopped` are ephemeral. Presence uses
`presence-chat.presence`. Channel auth is `POST /api/v1/broadcasting/auth` with
the same bearer access token; refresh tokens are never sent to Reverb.

`GET /users?q=...` returns at most 30 `UserSummary` values for the new-message
sheet. Search within conversation lists and loaded message pages remains local;
Phase 11 does not provide server full-text message search.

### Shop and products (7)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/shop/categories` | active ordered categories |
| GET | `/products` | cursor products; category/shop/search filters |
| GET | `/products/{id}` | `ProductDetail` |
| POST | `/products/{id}/favorite` | 201 idempotent relation |
| DELETE | `/products/{id}/favorite` | 204 |
| GET | `/shops/{id}` | Shop + owner summary |
| GET | `/shops/{id}/products` | cursor product summaries |

Product response uses integer VND:

```json
{
  "id": "01K...",
  "name": "Túi Mây mini",
  "price": 289000,
  "original_price": 349000,
  "rating": 4.8,
  "sold_count": 324,
  "shop": {
    "id": "01K...",
    "name": "Mây Studio",
    "owner": {"id":"01K...","username":"may.local","avatar_url":"https://cdn.example/avatar.jpg"}
  }
}
```

### Cart (4)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/cart` | cart, items, and current computed totals |
| POST | `/cart/items` | 201; `{product_id,quantity}` |
| PATCH | `/cart/items/{id}` | update positive quantity |
| DELETE | `/cart/items/{id}` | 204 |

`selected` is client-only checkout state and is not accepted or returned as
persisted truth. There is no `/addToCart` action route.

### Orders (4)

| Method | Path | Response / notes |
| --- | --- | --- |
| POST | `/orders` | 201 immutable price/product snapshots |
| GET | `/orders` | page-paginated authenticated-user orders |
| GET | `/orders/{id}` | order detail |
| POST | `/orders/{id}/cancel` | 200 transitioned order or 409 |

Create Order request:

```json
{
  "address_id": "01K...",
  "payment_method": "momo",
  "items": [{"product_id":"01K...","quantity":2}]
}
```

The server reloads products, validates stock, and calculates every amount; it
never trusts client prices. `/cancel` is deliberately an action endpoint because
it represents a guarded business transition with side effects, not arbitrary
status editing.

### Notifications (3)

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/notifications` | cursor list |
| PATCH | `/notifications/{id}/read` | 200 sets read state idempotently |
| POST | `/notifications/read-all` | 200 bulk transition with count |

Notifications carry `reference_type` and `reference_id` (`post`, `conversation`,
or `order`) for deep-link resolution. Database rows never store Flutter routes.

### Media upload and Moments (4)

`POST /media` accepts authenticated `multipart/form-data` fields `file` and
`type` (`image` or `video`). Phase 8 sets concrete limits per target; the
baseline is MIME allow-listing and configurable file/dimension/duration limits.

```json
{
  "success": true,
  "data": {
    "id": "01K...",
    "url": "https://cdn.example/media.jpg",
    "thumbnail_url": null,
    "type": "image"
  },
  "message": null
}
```

Images accept JPEG/PNG/WebP up to 10 MB. Videos accept MP4/MOV/WebM up to 100 MB.
The endpoint requires bearer auth and the `media-upload` rate limiter. Validation
checks detected MIME, not only the filename. The response is provider-neutral;
Flutter never receives Cloudinary credentials or `public_id`.

| Method | Path | Response / notes |
| --- | --- | --- |
| GET | `/moments` | active (`expires_at > now`) Moment list |
| POST | `/moments` | 201 from owned temporary `media_id`; server sets 24h expiry |
| DELETE | `/moments/{id}` | 204; owner only |

Create Moment request:

```json
{"media_id":"01K...","caption":"Một ngày thật đẹp"}
```

Moment data contains `id`, a `UserSummary` in `user`, provider-neutral `media`,
`caption`, `view_count`, `created_at`, and `expires_at`. Expired records are not
returned. `PATCH /me` additionally accepts owned temporary `avatar_media_id` and
`cover_media_id`; the backend resolves their URLs and marks them attached.

## Validation contract

Key rules (exact length/complexity values remain configurable backend policy):

- Register: display name required; normalized username unique and URL-safe;
  valid unique email; password required and confirmed by reset flows.
- Login: identifier and password required; error does not reveal which failed.
- Profile update: strings length-limited; URLs valid HTTPS where applicable.
- Create Post: content length-limited; visibility allow-listed; media IDs owned,
  unattached, correct type, and limited in count.
- Comment: non-empty content, valid Post, optional parent belongs to same Post;
  API enforces one displayed reply level.
- Message: membership required; type allow-listed; text requires content; image
  requires owned media; reply target belongs to same conversation.
- Product/cart: product active, quantity integer at least one and not above
  available stock.
- Order: non-empty distinct items, positive quantities, owned address, payment
  method allow-listed. Price/discount/shipping/total are server-computed.
- Upload: content MIME, size, dimensions/duration, malware/security policy, and
  caller quota are validated server-side.

Validation failures return 422 with field keys in API `snake_case`. Business
state races such as insufficient stock or cancelling a shipped order return 409.

## Phase 11.5 group chat endpoints

| Method | Path | Permission |
| --- | --- | --- |
| POST | `/conversations/groups` | authenticated; creator becomes owner |
| GET/PATCH | `/conversations/{id}` | member / owner or admin |
| POST | `/conversations/{id}/members` | owner or admin |
| DELETE | `/conversations/{id}/members/{userId}` | owner or admin, role rules apply |
| POST | `/conversations/{id}/leave` | member/admin; owner must transfer first |
| POST | `/conversations/{id}/transfer-owner` | owner |
| POST/DELETE | `/conversations/{id}/admins/{userId}` | owner |

Create requires `name` (2-80 characters) and 2-49 distinct other `member_ids`; total membership cannot exceed 50. Group responses add `name`, `description`, `avatar_url`, `created_by`, `owner`, `member_count`, `current_user_role`, and a `role` on every member. Avatar changes reuse an owned temporary image from `POST /media` through `media_id`.

## Phase 12 commerce corrections

All commerce routes require the access-token middleware. Product list query
names are `q`, `category` (ULID or slug), `shop`, `sort` (`newest`, `popular`,
`price_asc`, `price_desc`) and opaque `cursor`. Favorite responses are JSON 200
envelopes containing `product_id` and `is_favorite`.

Address CRUD is `GET/POST /addresses` and `PATCH/DELETE /addresses/{id}`.
Required fields are `receiver_name`, `phone`, `province`, `district`, `ward`,
`address_line`; `is_default` is optional.

Create Order accepts exactly:

```json
{"address_id":"01K...","shipping_method":"standard","payment_method":"cod","cart_item_ids":["01K..."]}
```

Cart write responses contain the refreshed whole Cart (`items`, `item_count`,
`subtotal`) so optimistic Flutter state can reconcile with server truth. Order
details use `shipping_address` and OrderItem snapshots, never the current Cart.

## Phase 13 Explore, Trending, and Search contract

All three discovery routes require an access token. `GET /explore` accepts
`category`, opaque `cursor`, and `limit` (maximum 30) and returns one data
object containing `trending_topics`, `suggested_creators`, and mixed `content`.
The category keys are `for_you`, `trending`, `technology`, `travel`,
`photography`, `entertainment`, `lifestyle`, `video`, and `shop`.

`GET /search?q=...&type=all` returns `users` (5), `posts` (10), `products`
(10), and per-section `has_more`. Typed tabs (`users`, `posts`, `products`)
return cursor-paginated arrays. User search covers display name and username,
never email. Posts are filtered by viewer visibility and Products by active
status. An empty query returns 422.

`GET /trending` extracts hashtags and lightweight configured topics from posts
visible to the viewer in the last seven days. Topic fields are `id`, `key`,
`title`, `slug`, `post_count`, and `score`. Explore content is a DTO projection,
not a database entity, and mixed results are deduplicated by `type + id`.

## Phase 14 notification and device contract

`GET /notifications?cursor=&limit=20` returns notification DTOs and metadata
`next_cursor`, `has_more`, and `unread_count`. A DTO contains actor summary,
stable type key, `reference_type`, `reference_id`, title/body/data, `is_read`,
`created_at`, and `read_at`. Users can only list or mutate their own rows.

`PATCH /notifications/{id}/read` marks one row; `POST
/notifications/read-all` performs one server-side bulk update; `GET
/notifications/unread-count` returns `{unread_count}`. `POST /devices` accepts
`token`, `platform` (`android`, `ios`, `web`), and optional `device_name`.
Registration is idempotent across refreshed tokens. `DELETE /devices/{id}` and
logout with optional `device_token` revoke the current installation.

## Phase 15 payment contract

- `POST /orders/{id}/payments` (authenticated, owned Order) accepts only
  `{ "provider": "momo" | "vnpay" }`. Amount is always read from the Order.
- `GET /payments/{id}` (authenticated owner) returns `id`, `order_id`,
  `provider`, `status`, `amount`, `payment_url`, and payment timestamps.
- `POST /payments/momo/ipn` and `GET|POST /payments/vnpay/ipn` are public
  provider callbacks. They require valid signatures and do not accept bearer
  identity as proof.
- `GET|POST /payments/return` is UX-only and redirects to
  `/payment/result?payment_id=...`; it never updates payment state.

Order Detail nests the latest `payment`. Stable payment errors include
`ORDER_ALREADY_PAID`, `ORDER_NOT_PAYABLE`, `PAYMENT_ALREADY_PENDING`,
`INVALID_PROVIDER`, `PAYMENT_GATEWAY_NOT_CONFIGURED`, `INVALID_SIGNATURE`,
`AMOUNT_MISMATCH`, `PAYMENT_MAPPING_MISMATCH`, and
`DUPLICATE_PROVIDER_TRANSACTION`.
