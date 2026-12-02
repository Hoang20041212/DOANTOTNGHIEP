# Notification domain (Phase 14)

## Flow and ownership

Social, chat, and order actions call the centralized Laravel `NotificationService`. It persists the notification first, broadcasts `notification.created` on `private-user.{userId}`, then dispatches `SendNotificationPush` after the database transaction commits. A Firebase outage therefore never rolls back a follow, like, comment, message, or order.

Business keys are `follow`, `post_like`, `post_comment`, `comment_reply`, `message`, `group_message`, `group_member_added`, `order_created`, `order_status`, and `system`. Navigation is represented only by `reference_type` (`user`, `post`, `conversation`, or `order`) plus a ULID. Push data includes these fields and `notification_id`; it never contains credentials or a full private entity.

Self notifications are discarded. Follow and like creation is idempotent and the service also refreshes a recent matching `type + actor_id + reference_id` row. Messages are not deduplicated. Every group recipient gets a separate row except the sender and muted members.

## Firebase setup

Backend uses FCM HTTP v1. Store the service-account JSON outside the repository and configure:

```dotenv
FCM_ENABLED=true
FCM_SERVICE_ACCOUNT=C:\secure\lume-firebase-service-account.json
QUEUE_CONNECTION=database
```

Run `php artisan queue:work --tries=3`. OAuth access tokens are cached; failed transient sends use bounded queue retries. FCM `UNREGISTERED`, `NOT_FOUND`, and invalid-token responses delete the matching hashed device token.

Flutter requires the Firebase project files generated for its real application IDs: `android/app/google-services.json` and, on macOS, `ios/Runner/GoogleService-Info.plist` plus Push Notifications and Background Modes/Remote notifications capabilities. Android applies the Google Services plugin only when its config exists, so Web and credential-free development builds remain usable. Android 13+ permission and iOS permission are requested without blocking authentication. Web push is intentionally not enabled in Phase 14; Web uses the persisted in-app center and Reverb.

Push tap and in-app tap share one reference resolver. A terminated/background push restores the existing auth session through the app router and then opens the referenced profile, post, conversation, or order. Foreground FCM does not create a second in-app row/banner: MySQL plus Reverb is authoritative.

## Local services and verification

Run MariaDB, Laravel API, Reverb, the queue worker, and Flutter. Automated tests fake the queue/gateway and never contact Firebase. A real Android FCM smoke requires valid Firebase files, backend service-account access, a queue worker, and a physical device or Play-enabled emulator. Permission denial affects only OS push; the in-app center remains functional.
