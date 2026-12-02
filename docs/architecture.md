# Lume architecture — Phase 11

Phase 11 tiếp tục nền tảng REST `/api/v1` của Phase 10. Laravel/MySQL là nguồn dữ
liệu chính cho Auth, Profile, Follow, Feed/Post, tương tác, Media Upload và
Moments và Chat. Explore và Shop vẫn dùng mock có chủ đích để giữ đúng phạm vi.

```text
Flutter UI
  └─ ChangeNotifier controllers (Auth / Profile / Feed / Media / Moments / Chat)
       └─ repository contracts
            └─ API repository implementations
                 └─ Dio ApiClient + auth/refresh interceptor
                      ├─ secure token storage
                      └─ Laravel /api/v1 → MySQL
```

Chat bổ sung nhánh realtime: `ChatRealtimeService → Pusher protocol → Laravel
Reverb → private-conversation.{id}`. REST/MySQL vẫn là nguồn sự thật; reconnect
sẽ refresh conversation và sync lại history, còn WebSocket chỉ giao event.

`AppDependencies.production()` là composition root của ứng dụng thật. Widget
test và preview có thể không truyền dependencies; khi đó app dùng repository
mock tách biệt, không có cờ mock ngầm trong production.

## Phase 11.5 group chat architecture

Group chat stays on `ConversationsScreen -> ChatController -> ChatRepository -> ApiClient -> Laravel`. It does not introduce a second controller, repository, message table, reaction table, or WebSocket channel family. Laravel policies derive access and management rights from `conversation_members.role`.

REST remains authoritative and Reverb is an acceleration layer. `message.sent` carries normal and system messages; `conversation.updated` causes clients to reload one conversation and also removes/unsubscribes a client that has lost membership. Direct chat and group chat are both production; Explore and Shop remain mock.

### Realtime runtime

The live path is `REST persist -> ShouldBroadcastNow -> Reverb -> private-conversation.{id} -> ChatRealtimeService -> ChatController -> notifyListeners`. Flutter keeps inbox-wide channel subscriptions so unopened conversations receive last-message and unread updates. Connection loss changes visible state to failed/reconnecting; a successful reconnect resubscribes and performs a one-time REST reconciliation with message-ID dedupe. There is no periodic polling and no queue dependency for chat broadcasts.

For local development, `WS_APP_KEY` must equal `REVERB_APP_KEY`. The checked-in launcher `tool/run_lume_dev.ps1` reads this value from `backend/.env`; it never prints or passes `REVERB_APP_SECRET` to Flutter.

## API và môi trường

Base URL được truyền lúc build/run, không hard-code theo máy:

```bash
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
flutter build web --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

| Môi trường | Base URL điển hình |
| --- | --- |
| Android emulator | `http://10.0.2.2:8000/api/v1` |
| Android thật + `adb reverse` | `http://127.0.0.1:8000/api/v1` |
| Flutter Web local | `http://127.0.0.1:8000/api/v1` |
| Production | URL HTTPS truyền bằng `--dart-define` |

HTTP cleartext chỉ được bật trong Android debug manifest. Bản release phải dùng
HTTPS. Flutter Web cần origin đang chạy app xuất hiện trong
`CORS_ALLOWED_ORIGINS` của Laravel.

## Web URL routing

Flutter Web dùng `go_router` trên Router API và `usePathUrlStrategy()`, nên URL
không còn dạng hash `/#/...`. Các route gốc hiện có:

```text
/login
/register
/forgot-password
/reset-password?email=...
/home
/explore
/shop
/messages
/users/{userId}
```

`/users/{userId}` is the canonical Profile URL and `userId` is `User.id`.
Legacy `/profile`, `/profile?id=...`, `/profile.php?id=...`, and single-segment
username links redirect to `/users/...`.

Production static hosting must use this SPA fallback after any `/api/*` rule:

```text
/* -> /index.html (status 200)
```

`/` tự chuyển sang `/login` hoặc `/home` theo phiên đăng nhập. Route cần đăng
nhập sẽ chuyển sang `/login?from=...` và quay lại route ban đầu sau khi đăng
nhập thành công. Reload, browser Back và Forward giữ đúng URL.

Khi deploy static `build/web`, web server phải rewrite mọi đường dẫn không phải
file thật về `/index.html`. Route `/api/*` phải được ưu tiên chuyển tới Laravel
trước rule SPA fallback.

## Phiên đăng nhập và refresh token

- Access/refresh token được lưu bằng `flutter_secure_storage`, không dùng
  `SharedPreferences` hay ghi vào source.
- Mỗi request có access token sẽ nhận `Authorization: Bearer ...`.
- Khi server trả `401` với `UNAUTHENTICATED`, interceptor chỉ tạo một refresh
  request dùng chung (single-flight), kể cả khi nhiều request lỗi đồng thời.
- Refresh thành công ghi cặp token đã rotate và retry request đúng một lần.
- Refresh thất bại xoá token, để router guard đưa app về màn đăng nhập và không lặp vô hạn.
- Logout ưu tiên revoke phía server nhưng luôn xoá phiên cục bộ kể cả khi mạng
  lỗi.

Trên Android/iOS, plugin dùng secure storage của nền tảng. Trên Web, mức bảo vệ
phụ thuộc Web Crypto, origin và an toàn XSS của chính ứng dụng; không nên xem
local browser storage là tương đương phần cứng bảo mật trên thiết bị.

## Quy ước dữ liệu

- JSON dùng `snake_case`, model Dart dùng `camelCase`.
- Timestamp qua API là ISO 8601 UTC; client hiển thị thời gian tương đối.
- ID public là ULID 26 ký tự.
- Pagination feed/comment dùng cursor và client loại trùng ID khi nối trang.
- Like/save/follow cập nhật optimistic; lỗi API sẽ rollback và hiện thông báo.

## Trạng thái migration mock → API

| Module | Phase 11 |
| --- | --- |
| Auth, Profile, Follow | Laravel API |
| Feed, Post, Like, Save, Comment | Laravel API |
| Media Upload, Moments | Laravel API + Cloudinary/MySQL |
| Chat REST + Reverb realtime | Laravel API + MySQL |
| Explore, Shop/Cart/Order | Mock |
| Push, payment, AI moderation | Chưa triển khai |

## Phase 10: media và Moments

Luồng production mới là `UI → Controller → MediaRepository/MomentRepository →
ApiClient → Laravel`. `image_picker` trả `XFile`; code dùng bytes và multipart nên
không import `dart:io`, đồng thời tương thích Web, Android và iOS.

Laravel nhận file đã xác thực tại `POST /media`, kiểm tra MIME và kích thước rồi ký
request Cloudinary ở server. Credential chỉ nằm trong `.env`. `post_media` được mở
rộng thành media registry dùng chung: upload bắt đầu ở trạng thái `temporary`, sau
đó chuyển thành `attached_post`, `attached_moment` hoặc `attached_profile`. Media
tạm/orphan là đầu vào cho cleanup job ở phase sau; thay avatar/cover chưa xóa asset
cũ ngay để tránh mất dữ liệu.

Moment lưu `media_id`, bản sao URL/type để tương thích dữ liệu cũ, và `expires_at =
created_at + 24h`. Backend chỉ trả bản ghi còn hạn; client cũng lọc phòng thủ nhưng
không quyết định thời hạn.

| Module | Phase 11 |
| --- | --- |
| Auth, Profile, Follow, Feed/Post, Post Media, Like, Save, Comment | Laravel API |
| Media Upload, Moments | Laravel API + Cloudinary/MySQL |
| Chat REST + Reverb realtime | Laravel API + MySQL |
| Explore, Shop | Mock |
| Payment, FCM, AI, Admin | Chưa triển khai |

## Phase 12 commerce architecture

Shop production now follows `Widget -> Shop/Cart/Address/Order repository ->
ApiClient -> Laravel controller -> Eloquent/MySQL`. Search is debounced 300 ms;
category and sort filters execute on the backend. CartController loads server
state at Shop startup and performs optimistic writes with rollback.

Checkout is an aggregate transaction, not a sequence of client-authoritative
writes. Laravel locks Product rows, computes integer-VND totals, creates snapshot
rows, updates inventory and removes purchased CartItems atomically. Flutter
reloads Cart after order creation. Profile Shop remains unchanged for a later
integration; the main Shop screen is the Phase 12 priority.

| Module | Phase 12 |
| --- | --- |
| Auth, Profile, Follow, Social, Media, Moments, Chat | Laravel API + MySQL |
| Shop, Products, Favorites, Cart, Addresses, Orders | Laravel API + MySQL |
| Explore, push notification, payment gateway, AI, Admin | Mock/not implemented |

## Phase 13 Explore architecture

Production discovery follows `ExploreScreen -> ExploreController ->
ExploreRepository -> ApiClient -> Laravel ExploreController -> ExploreService
-> MySQL`. `AppDependencies.production()` always supplies the API repository.
No Explore, Trending, or Suggested Creator table exists: the service reads
Users, Follows, Posts, Post Media, Likes, Comments, Products, Categories, and
Shops. Visibility is enforced before serialization.

Explore Ranking v1 is heuristic, not AI. It combines decaying recency, likes,
comments, a followed-author boost, and Product sales/rating. Trending candidates
are restricted to seven days. Search uses MySQL `LIKE` plus practical indexes.
Flutter debounces 300 ms, rejects stale responses with a sequence number,
deduplicates pagination with `type + id`, and performs optimistic Follow,
Like, Save, and Product Favorite updates through the existing repositories.

| Module | Phase 13 |
| --- | --- |
| Auth, Profile, Follow, Social, Media, Moments, Chat | Laravel API + MySQL |
| Shop, Products, Favorites, Cart, Addresses, Orders | Laravel API + MySQL |
| Explore, Search, Trending, Suggested Creators | Laravel API + MySQL aggregation |
| FCM, real payment gateway, AI, Admin | Not implemented |

## Phase 14 notification architecture

`Domain action -> NotificationService -> MySQL -> private-user.{id} Reverb +
queued SendNotificationPush -> FCM HTTP v1`. MySQL is the source of truth and
push is a best-effort transport. Flutter's NotificationController owns cursor
history, persisted unread count, optimistic read state, realtime insertion,
and retry/empty states. Push and in-app taps share a reference resolver.

## Phase 15 payment boundary

`Flutter Checkout -> Order API -> Payment API -> PaymentService ->
PaymentGateway -> MoMo/VNPay`. Provider IPNs return through public signed
routes to `PaymentService`, which locks Payment and Order rows and persists the
state before Flutter displays success. Return redirects never mark a payment
paid. Inventory remains reserved at Order creation and is restored only by
Order cancellation or the scheduled expiry service.

Reverb remains the foreground realtime transport for chat and notification
badge updates. FCM targets background/terminated mobile delivery and never
replaces the conversation socket. Foreground FCM deliberately creates no
second UI event, preventing Reverb + FCM duplication.
