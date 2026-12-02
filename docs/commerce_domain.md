# Commerce domain — Phase 12

Phase 12 replaces Shop production mock data with authenticated Laravel REST +
MySQL persistence. A seller is a normal `User` that owns at most one `Shop`;
`shop.id` and `owner_user_id` are distinct identifiers. All domain primary keys
are ULIDs and all VND amounts are integers.

## Aggregate boundaries

- Catalog: `Shop -> Product -> product_media -> post_media`. Product images
  reuse the Phase 10 media registry and Cloudinary URLs.
- Cart: each user has one persisted `Cart`; `(cart_id, product_id)` is unique.
  Adding the same product merges quantity. The backend computes `item_count`,
  line totals and subtotal.
- Checkout: an owned Address, selected persisted CartItems, shipping method and
  payment method are the only client inputs. Prices and totals never come from
  Flutter.
- Order: OrderItems and `shipping_address_snapshot` are immutable purchase-time
  snapshots. Product price/name/image changes do not alter existing orders.

## Checkout transaction and concurrency

`POST /orders` runs in one database transaction. It verifies CartItem ownership,
locks all selected Product rows with `SELECT ... FOR UPDATE`, validates active
state and stock, calculates totals, creates Order/OrderItems/Payment, decrements
stock, increments sold count and deletes purchased CartItems. Any failure rolls
the complete operation back. This row lock prevents two concurrent checkouts
from both purchasing the last unit.

Shipping is fixed for this phase: `standard = 30000`, `express = 50000`. COD,
MoMo and VNPay create a pending Payment record; no gateway is called and no
online payment is reported as successful.

Orders can be cancelled only in `pending` or `confirmed`. Cancellation locks the
Order and Product rows, restores stock, reverses sold count and sets status to
`cancelled` in one transaction.

## Authorization and errors

Catalog is read through an authenticated app session. Favorites, cart,
addresses and orders are always scoped to the current access-token user.
Foreign resources return not found and cannot be mutated. Stable business error
codes are `OUT_OF_STOCK`, `PRODUCT_UNAVAILABLE`, `INVALID_QUANTITY`,
`INVALID_ADDRESS`, and `ORDER_NOT_CANCELLABLE`.

Commerce writes are rate limited; order creation has a stricter six-per-minute
limit per user. Product lists use opaque cursor pagination; order lists use page
pagination.

## Seed and remaining scope

Development seed creates 7 shops, 8 categories, 30 active products and two
Cloudinary media rows per product, linked to the existing ten users including
`demo@lume.vn`. Explore, push notifications, real MoMo/VNPay, AI, seller/admin
dashboards and advanced vouchers remain outside Phase 12.

## Phase 15 payment extension

COD creates a pending Payment without a gateway URL. MoMo and VNPay create the
Order first and then use `POST /orders/{id}/payments`; each retry is a new
Payment row for the same payable Order. Amount is always copied from the Order.
Gateway, IPN, retry, timeout, and stock rules are specified in
`payment_domain.md`. Phase 15 does not implement seller payout/settlement.
