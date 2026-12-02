# Lume model audit and mapping — Phase 7

## Audit result

The project currently has 17 public model classes and 4 model enums across 16
model files. Private classes inside widgets are local presentation helpers, not
backend models.

| Current Flutter model | Classification | Backend mapping / decision |
| --- | --- | --- |
| `User` | canonical entity | `users`; the only account identity |
| `Follow` | relation entity | `follows`; joins two canonical User IDs |
| `AuthUser` | response DTO | compact `User`; `AuthUser.id == User.id` |
| `UserProfile` | view model | User detail + relation counts + viewer state + included content |
| `ProfileMedia` | UI model | media projection used by Profile; no table of its own |
| `Post` | legacy UI model | `posts` + nested `UserSummary` + media + viewer state |
| `Story` | legacy UI model | maps to `Moment`; branding is “Moments” |
| `ExploreItem` | response/view DTO | composed Explore result; no `explore_items` table |
| `TrendingTopic` | response/view DTO | aggregate/search output; no table required now |
| `SuggestedCreator` | response/view DTO | `UserSummary` plus suggestion context |
| `Product` | entity-shaped UI model | `products`; `sellerId` migrates to `shopId` via adapter |
| `Seller` | legacy UI model | `Shop` + owner `UserSummary`; no seller identity/table |
| `ShopCategory` | entity-shaped UI model | `product_categories` (`ProductCategory` in API/domain) |
| `CartItem` | mutable UI model | `cart_items` + nested Product; receives server item ID later |
| `ChatUser` | response DTO | `UserSummary` plus transient presence; no `chat_users` table |
| `Conversation` | legacy UI model | summary DTO; members replace hard-coded participant |
| `ChatMessage` | entity-shaped UI model | `messages` + sender/reaction projections |

Screen-local enums such as `PaymentMethod`, `ShippingMethod`, filters, and tabs
remain UI state. Backend enum values are specified in the API/schema documents.

## Duplicate data found

- User ID/name/username/avatar/verification repeat in `AuthUser`, `UserProfile`,
  `ChatUser`, `SuggestedCreator`, `Seller`, `Post`, `Story`, and `ExploreItem`.
- `Post` embeds author presentation fields and a preformatted `timeAgo`.
- `Product` embeds category text and references a legacy Seller ID rather than
  the canonical Shop ID.
- `Conversation` stores one `participantId`, while membership belongs in
  `conversation_members`.
- `UserProfile.isFollowing` and mock follow state are viewer-specific computed
  values, not User columns.
- Auth mock IDs already match Profile IDs for demo accounts. Other fixtures use
  feature-prefixed IDs; API migration replaces them with canonical ULIDs.

These duplicates are acceptable in response DTOs when they are bounded nested
summaries. They must not become duplicate database identities or columns.

## Canonical identity and projections

`User` owns `id`, `username`, `email`, `displayName`, `avatarUrl`, `bio`,
`coverUrl`, `location`, `website`, `isVerified`, `accountStatus`, `createdAt`, and
`updatedAt`. It never stores a password. Auth credentials, OAuth identities,
password hashes, and refresh-token state are backend concerns.

Recommended projections prevent over-fetching:

- `UserSummary`: id, username, display name, avatar, verification.
- `UserProfileDetail`: public profile, counts, and `is_following`.
- `PostDetail`: Post plus one `UserSummary`, media, counts, viewer flags.
- `ProductSummary`: card fields, primary image, shop summary.
- `ProductDetail`: full product, media, category, shop and owner summary.
- `ConversationSummary`: members, last message, unread count, updated time.

## Relation and state decisions

- Follow state is existence of `(follower_id, following_id)`; APIs may compute
  `is_following`.
- Likes, saved posts, and product favorites are pivot relations; `is_*` values
  are computed for the authenticated viewer.
- Read state uses `conversation_members.last_read_message_id`, not a `seen`
  boolean duplicated on every message.
- A direct conversation still uses member rows. The schema permits `group`, but
  group UI/business behavior is out of scope.
- A share currently records a share event/counter only; it does not create a new
  Post. Reposting would later add nullable `shared_post_id` in a versioned API.
- `cart_items.selected` is client-only checkout selection and is not persisted.
- Order items snapshot product name, image, unit price, shop, quantity, and
  totals so historical orders do not change when Product changes.

## Compatibility strategy

No current model, mock dataset, controller, or widget is removed in Phase 7.
Phase 8 introduces API DTOs and explicit mappers per domain. Optional fields are
added to legacy UI models only when a mapper cannot preserve their constructors.
This keeps UI tests stable while data sources migrate incrementally.
