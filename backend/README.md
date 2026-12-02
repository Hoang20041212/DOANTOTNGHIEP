# Lume Backend

Laravel 12 REST + Reverb API cho Flutter Lume. Phase 11 dùng thật Auth,
User/Profile, Follow, Feed/Post, Media/Moments và direct Chat.

## Yêu cầu và cài đặt

- PHP 8.2+ với `curl`, `fileinfo`, `mbstring`, `openssl`, `pdo_mysql`, `xml`
- Composer 2
- MySQL 8+ hoặc MariaDB tương thích

```bash
composer install
cp .env.example .env
php artisan key:generate
```

Tạo database UTF-8, cấu hình `DB_*` trong `.env`, sau đó:

```sql
CREATE DATABASE lume CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

```bash
php artisan migrate --seed
php -d upload_max_filesize=110M -d post_max_size=115M -S 0.0.0.0:8000 -t public public/index.php
```

API base URL local là `http://127.0.0.1:8000/api/v1`. Tài khoản seed:
`demo@lume.vn` / `Lume123!`.

## Chạy API + Reverb + Flutter local

Mở hai terminal trong `backend`:

```bash
php artisan serve --host=0.0.0.0 --port=8000
php artisan reverb:start --host=0.0.0.0 --port=8080
```

```bash
flutter run \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
  --dart-define=WS_SCHEME=ws \
  --dart-define=WS_HOST=127.0.0.1 \
  --dart-define=WS_PORT=8080 \
  --dart-define=WS_APP_KEY=lume-local-key
```

Android emulator thay loopback bằng `10.0.2.2`. Với thiết bị thật đang kết nối
ADB, có thể chạy:

```bash
adb reverse tcp:8000 tcp:8000
```

rồi tiếp tục dùng `127.0.0.1`. Nếu không dùng ADB reverse, truyền IP LAN của máy
chạy Laravel. Flutter Web phải dùng origin có trong `CORS_ALLOWED_ORIGINS`.

## Token và CORS

Access token mặc định hết hạn sau 15 phút; refresh token sau 30 ngày. Database
chỉ lưu SHA-256 hash của refresh token. Refresh token rotate sau mỗi lần dùng;
logout revoke phiên hiện tại; tái sử dụng token cũ sẽ revoke cả token family.

`CORS_ALLOWED_ORIGINS` là danh sách origin phân cách bằng dấu phẩy. Development
chỉ cho phép localhost/127.0.0.1; production phải cấu hình chính xác origin HTTPS
và không dùng wildcard khi bật credentials.

## Kiểm tra

```bash
php artisan test
./vendor/bin/pint --test
```

Test Laravel dùng SQLite in-memory, không xoá dữ liệu MySQL local. Smoke Flutter
với backend thật:

```bash
dart -DAPI_BASE_URL=http://127.0.0.1:8000/api/v1 tool/phase9_smoke.dart
```

Smoke đăng nhập, đọc feed, tạo post, like, save, comment, dựng lại client từ cặp
token đã lưu và xác nhận phiên/post vẫn đọc được từ Laravel.

## Phase 10 media configuration

Configure Cloudinary only in `backend/.env` (never in Flutter):

```dotenv
CLOUDINARY_CLOUD_NAME=
CLOUDINARY_API_KEY=
CLOUDINARY_API_SECRET=
CLOUDINARY_FOLDER=lume
CLOUDINARY_CA_BUNDLE=
CLOUDINARY_CONNECT_TIMEOUT=10
CLOUDINARY_TIMEOUT=110
CLOUDINARY_RETRY_ATTEMPTS=3
CLOUDINARY_RETRY_DELAY_MS=300
```

PHP's request limits must be higher than Lume's validation limits (10 MB for
images and 100 MB for videos). The local server command above sets
`upload_max_filesize=110M` and `post_max_size=115M`; configure equivalent or
higher values in the active PHP-FPM/Apache `php.ini` in deployment. If PHP's
limit is lower, it rejects the multipart body before Laravel can validate it.

`CLOUDINARY_CA_BUNDLE` is optional in normal deployments. Set it to a trusted
CA bundle path only when the local PHP runtime has no system CA configuration;
TLS verification remains enabled.

Cloudinary requests use a 10-second connection timeout, a 110-second request
timeout, and up to three attempts with exponential backoff. Only transient
connection failures, rate limits, and selected 5xx responses are retried;
authentication, signature, TLS verification, and invalid-file responses are
not retried. Every retry reopens the upload stream and reuses the same signed
`public_id`, avoiding duplicate Cloudinary assets if a response is lost.

After changing Cloudinary environment values, clear cached Laravel state and
restart long-running PHP processes:

```bash
php artisan config:clear
php artisan cache:clear
```

Keep SSL verification enabled. To diagnose the exact server environment, run
`curl -Iv https://api.cloudinary.com` and an equivalent Laravel `Http` request
from that same host/container/process context, not only from the developer
machine.

The backend uses Cloudinary's signed HTTPS upload API directly, so no extra
Laravel Cloudinary package is required. Uploads enter `post_media` as
`temporary`; successful post, Moment, avatar, or cover operations mark them
attached. Failed create operations leave an identifiable orphan for a future
age-based cleanup job. Replaced avatar/cover assets are retained for now.

Production API modules through Phase 12 include Auth, Profile, Follow,
Feed/Post, Post Media, Like, Save, Comment, Media Upload, Moments, Chat, Shop,
Products, Favorites, Cart, Addresses, and Orders. Explore remains mock. Run additive migrations with `php artisan migrate`; do not use
`migrate:fresh` on a database whose data must be retained.

## Phase 11 chat/realtime

Set matching `REVERB_APP_ID`, `REVERB_APP_KEY`, and `REVERB_APP_SECRET` in
`.env`; `BROADCAST_CONNECTION=reverb`. For production, Laravel can publish to
`https://ws.domain.com` and Flutter uses `WS_SCHEME=wss` via
the documented `WS_*` dart-defines. Proxy WebSocket upgrades to port 8080 and
keep `/api/v1/broadcasting/auth` on the API origin.

Seed creates 8 direct conversations, 80 messages, reactions, and read cursors
for the demo account. Local verification uses two browser profiles (or Web +
Android): log in as two seeded users, open the same chat, then verify text,
reply, reaction, seen, typing, and image delivery without refresh. Reload both
clients to verify MySQL persistence.

Automated two-session smoke (API and Reverb must already be running):

```bash
SMOKE_USER_B=seed-user@example.com \
SMOKE_WS_APP_KEY=your-reverb-app-key \
dart run tool/phase11_realtime_smoke.dart
```

The script verifies text, reply, reaction, read/seen event, typing client event,
Cloudinary image message, realtime delivery to the other bearer session, and a
final REST history reload.

Phase 11 production modules: Auth, Profile, Follow, Feed/Post, Media, Moments,
Chat REST, and Chat Realtime. Explore and Shop remain mock. Mute persistence,
block, group chat, FCM, payments, AI, and admin are not implemented.

## Phase 11.5 group chat

Direct and group chat are production. Group endpoints are under `/api/v1/conversations`: create via `/groups`, fetch/update via `/{conversation}`, manage `members` and `admins`, transfer ownership, and leave. Groups reuse the Phase 11 message/reaction/read/realtime infrastructure and the `private-conversation.{id}` channel. All group transitions persist a system message and broadcast `conversation.updated`.

The creator is owner; owner/admin manage membership, only owner manages admins/ownership, and owner must transfer before leaving. Maximum size is 50. Group avatar upload reuses `POST /media`; group deletion, FCM, calls, voice, E2EE, mentions, polls, and invite links remain out of scope.

## Phase 12 commerce

Run the additive commerce migration with `php artisan migrate` (never
`migrate:fresh` on development data). `php artisan db:seed` creates 7 Shops, 8
Categories and 30 Products linked to existing seeded Users. Product media reuses
`post_media` and Cloudinary.

Checkout receives owned CartItem IDs and an Address ID. Laravel locks Product
rows inside a transaction, computes totals, writes immutable snapshots, updates
stock/sold count and removes purchased CartItems. COD/MoMo/VNPay Payments remain
`pending`; Phase 12 does not call a payment gateway.

## Local realtime processes

Chat broadcasting uses `ShouldBroadcastNow`, so a queue worker is not required. Local realtime needs all four processes/services: MySQL/MariaDB, Laravel API, Laravel Reverb, and Flutter. On Windows, the safe launcher is:

```powershell
powershell -ExecutionPolicy Bypass -File tool/run_lume_dev.ps1
```

The launcher reads the public `REVERB_APP_KEY` from `backend/.env` and passes it to Flutter as `WS_APP_KEY`. Starting Flutter without that define while Reverb uses a different key causes the WebSocket handshake to fail even though REST and MySQL continue to work. Never pass `REVERB_APP_SECRET` to Flutter or log bearer tokens.

In debug builds, `[ChatRealtime]` logs show connection, channel authorization/subscription, and event names. After a disconnect, Flutter reconnects with backoff, re-authenticates using the current access token, resubscribes loaded inbox conversations, and performs a deduplicated REST recovery for missed events. This is recovery, not polling.

## Phase 13 Explore/Search

Authenticated discovery endpoints are `GET /api/v1/explore`,
`GET /api/v1/trending`, and `GET /api/v1/search`. They aggregate existing
Users, Posts, Post Media, Products, Shops, Follows, Likes, and Comments; there
are no Explore/Trending/Suggested Creator tables.

Run the additive search-index migration with `php artisan migrate`. Explore
Ranking v1 is a seven-day-aware heuristic based on recency, engagement,
relationship, and Product sales/rating. Search uses MySQL `LIKE`, enforces Post
visibility, and returns active Products only. Verify with
`php artisan test --filter=ExploreApiTest`.

FCM, real payment gateways, AI recommendation/moderation, and Admin remain out
of Phase 13 scope.

## Phase 15 payment gateways

MoMo and VNPay are implemented behind `PaymentGateway` and `PaymentService`;
COD remains gateway-free. Copy the blank Phase 15 values from `.env.example`,
use sandbox merchant credentials, and expose the IPN routes through public
HTTPS. Never put gateway secrets in Flutter.

Run the additive migration and expiry scheduler (never `migrate:fresh`):

```bash
php artisan migrate
php artisan schedule:work
```

The app opens the Laravel-created `payment_url`; verified IPN updates MySQL and
Flutter refreshes `GET /api/v1/payments/{id}` on return/resume. Marketplace
seller payout and automated refunds are not part of Phase 15. Without merchant
credentials, automated gateway tests pass with fake HTTP but sandbox E2E
remains pending and must not be reported as real-payment acceptance.

## Phase 14 notifications and FCM

Run `php artisan migrate` to create ULID-backed `notifications` and
`device_tokens`. Notification REST endpoints are `GET /notifications`, `PATCH
/notifications/{id}/read`, `POST /notifications/read-all`, and `GET
/notifications/unread-count`; device registration is `POST /devices` and
`DELETE /devices/{id-or-token}`.

Database writes are immediate. FCM HTTP v1 sends run through
`SendNotificationPush`, so production should use a durable queue and
`php artisan queue:work --tries=3`. Configure `FCM_ENABLED` and the absolute
`FCM_SERVICE_ACCOUNT` path; never place the service-account JSON in this repo.
See `docs/notification_domain.md` for Firebase platform setup and smoke steps.
