# Payment domain — Phase 15

## Scope and architecture

Lume supports `cod`, `momo`, and `vnpay`. Flutter never receives provider
secrets and never supplies an amount. It creates an Order, asks Laravel to
create a Payment from `orders.total_amount`, opens the returned provider URL,
and later reads the verified Payment state from Laravel.

`PaymentService` owns orchestration and persistence. `PaymentGateway` is the
provider boundary, implemented by `MomoPaymentGateway` and
`VnPayPaymentGateway`. Controllers only validate/authorize requests and map
provider acknowledgements.

## State machine

```text
pending -> processing -> paid
                      -> failed -> new payment attempt
                      -> cancelled
pending/processing -> expired
paid -> refunded (schema/state prepared; refund API is not implemented)
```

`paid -> pending` is forbidden. One Order may have many Payment attempts, but
only one `pending`/`processing` attempt at a time. A paid Order cannot create a
new attempt.

## COD and stock

COD creates an Order and a pending COD Payment without a gateway URL. As in
Phase 12, checkout reserves inventory by decrementing stock in the Order
transaction. Payment success never decrements stock again. User cancellation
or scheduled online-payment expiry restores stock and sold count under row
locks exactly once.

Online attempts expire after `PAYMENT_TIMEOUT_MINUTES` (15 by default).
`payments:expire`, scheduled every minute, marks the Payment expired, cancels
the Order, and restores stock. Production must run Laravel Scheduler.

## MoMo sandbox

Lume uses MoMo One-Time Wallet `captureWallet` at
`POST /v2/gateway/api/create`. Laravel generates unique `requestId` and
provider `orderId`, signs the documented ordered string with HMAC-SHA256, and
stores only a sanitized response. `POST /payments/momo/ipn` verifies the IPN
signature, partner, request/order mapping, transaction ID, and amount before
updating MySQL.

## VNPay sandbox

Lume builds a VNPay 2.1.0 payment URL, sorts and RFC1738-encodes parameters,
converts VND to `vnp_Amount = amount * 100`, and signs with HMAC-SHA512.
`GET|POST /payments/vnpay/ipn` verifies `vnp_SecureHash`, reference, unique
transaction number, and amount. Return URL is UX-only; verified IPN is the
source of truth.

## Security and operations

- Credentials exist only in `backend/.env`; `.env.example` contains blanks.
- User endpoints verify bearer authentication and Order/Payment ownership.
- Create Payment is limited to six requests per minute per user.
- IPNs are public and protected by provider signatures, amount/reference
  validation, unique provider transaction IDs, and database row locks.
- Replayed IPNs do not repeat stock changes or `payment_success` notifications.
- Logs contain provider, Payment ID, sanitized transaction ID and status—never
  secrets, raw signatures, bearer tokens, or banking/card data.
- Production requires HTTPS and public provider-reachable IPN URLs.

## Current limitation

Phase 15 collects into one platform/demo merchant account. It does not split
or settle money to marketplace sellers and does not claim automated refunds.
Sandbox end-to-end verification requires merchant credentials and a public
HTTPS tunnel/domain for IPNs.
