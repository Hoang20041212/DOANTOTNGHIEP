<?php

namespace Tests\Feature;

use App\Models\Address;
use App\Models\Cart;
use App\Models\Notification;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use App\Models\Voucher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class Phase16PaymentVoucherShippingTest extends TestCase
{
    use RefreshDatabase;
    private User $buyer; private User $seller; private Shop $shop; private Product $product; private Address $address; private string $buyerToken; private string $sellerToken;

    protected function setUp(): void
    {
        parent::setUp();
        $this->buyer = User::factory()->create(); $this->seller = User::factory()->create(['is_verified' => true]);
        $this->buyerToken = $this->tokenFor($this->buyer); $this->sellerToken = $this->tokenFor($this->seller);
        $this->shop = Shop::create(['owner_user_id' => $this->seller->id, 'name' => 'Phase 16 Shop', 'slug' => 'phase-16-shop', 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Phase 16', 'slug' => 'phase-16', 'is_active' => true]);
        $this->product = Product::create(['shop_id' => $this->shop->id, 'category_id' => $category->id, 'name' => 'Phase 16 Product', 'slug' => 'phase-16-product', 'price' => 200000, 'stock' => 5, 'status' => 'active']);
        $this->address = Address::create(['user_id' => $this->buyer->id, 'receiver_name' => 'Buyer', 'phone' => '0901234567', 'province' => 'HCM', 'district' => '1', 'ward' => 'Bến Nghé', 'address_line' => '1 Lume', 'is_default' => true]);
        config()->set(['services.vnpay.tmn_code' => 'LUMETEST', 'services.vnpay.hash_secret' => 'vnpay-secret', 'services.vnpay.payment_url' => 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html', 'services.vnpay.return_url' => 'https://lume.test/return', 'services.shipping.provider' => 'local', 'services.shipping.webhook_secret' => 'shipping-secret']);
    }

    public function test_voucher_quote_is_server_side_and_enforces_rules(): void
    {
        $voucher = $this->voucher(['code' => 'SAVE50', 'discount_type' => 'percentage', 'discount_value' => 50, 'max_discount' => 60000, 'min_order_value' => 100000]);
        $item = $this->cartItem(1);
        $this->withToken($this->buyerToken)->postJson('/api/v1/checkout/quote', ['address_id' => $this->address->id, 'cart_item_ids' => [$item->id], 'voucher_code' => 'save50'])
            ->assertOk()->assertJsonPath('data.subtotal', 200000)->assertJsonPath('data.discount_amount', 60000)->assertJsonPath('data.shipping_options.0.total_fee', 30000)->assertJsonPath('data.shipping_options.0.total_amount', 170000);
        $voucher->update(['min_order_value' => 300000]);
        $this->withToken($this->buyerToken)->postJson('/api/v1/vouchers/apply', ['address_id' => $this->address->id, 'cart_item_ids' => [$item->id], 'voucher_code' => 'SAVE50'])->assertStatus(422)->assertJsonPath('code', 'VOUCHER_MINIMUM_NOT_MET');
        $voucher->update(['min_order_value' => 0, 'expires_at' => now()->subMinute()]);
        $this->withToken($this->buyerToken)->postJson('/api/v1/checkout/quote', ['address_id' => $this->address->id, 'cart_item_ids' => [$item->id], 'voucher_code' => 'SAVE50'])->assertStatus(422)->assertJsonPath('code', 'VOUCHER_EXPIRED');
    }

    public function test_paid_callback_consumes_voucher_once_and_never_decrements_stock_twice(): void
    {
        $voucher = $this->voucher(['code' => 'PAID20', 'discount_type' => 'fixed', 'discount_value' => 20000, 'usage_limit' => 1]);
        [$order, $payment] = $this->onlineCheckout('PAID20');
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 4]);
        $payload = $this->vnpPayload($payment, true);
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($payload))->assertOk()->assertJsonPath('RspCode', '00');
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($payload))->assertOk()->assertJsonPath('RspCode', '00');
        $this->assertDatabaseHas('payments', ['id' => $payment->id, 'status' => 'paid']);
        $this->assertDatabaseHas('orders', ['id' => $order->id, 'payment_status' => 'paid', 'status' => 'confirmed']);
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 4]);
        $this->assertDatabaseHas('vouchers', ['id' => $voucher->id, 'used_count' => 1]);
        $this->assertDatabaseHas('voucher_usages', ['checkout_group_id' => $order->checkout_group_id, 'status' => 'consumed']);
        $this->assertSame(1, Notification::query()->where('type', 'payment_success')->count());
    }

    public function test_failed_payment_releases_stock_and_voucher_then_retry_reserves_again(): void
    {
        $this->voucher(['code' => 'RETRY10', 'discount_type' => 'fixed', 'discount_value' => 10000, 'usage_limit' => 1]);
        [$order, $payment] = $this->onlineCheckout('RETRY10');
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($this->vnpPayload($payment, false)))->assertOk();
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 5]);
        $this->assertDatabaseHas('voucher_usages', ['checkout_group_id' => $order->checkout_group_id, 'status' => 'released']);
        $retry = $this->withToken($this->buyerToken)->postJson("/api/v1/orders/{$order->id}/retry-payment", ['provider' => 'vnpay'])->assertCreated()->json('data');
        $this->assertNotSame($payment->id, $retry['id']);
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 4]);
        $this->assertDatabaseHas('voucher_usages', ['checkout_group_id' => $order->checkout_group_id, 'status' => 'reserved']);
    }

    public function test_shipping_quote_shipment_ownership_tracking_and_webhook_signature(): void
    {
        $item = $this->cartItem(1);
        $orderId = $this->withToken($this->buyerToken)->postJson('/api/v1/orders', ['address_id' => $this->address->id, 'shipping_method' => 'standard', 'payment_method' => 'cod', 'cart_item_ids' => [$item->id]])->assertCreated()->json('data.id');
        $order = Order::findOrFail($orderId); $order->update(['status' => 'confirmed']);
        $this->withToken($this->tokenFor(User::factory()->create(['is_verified' => true])))->postJson("/api/v1/seller/orders/{$order->id}/shipment")->assertNotFound();
        $shipment = $this->withToken($this->sellerToken)->postJson("/api/v1/seller/orders/{$order->id}/shipment")->assertCreated()->assertJsonPath('data.provider', 'local')->json('data');
        $this->withToken($this->buyerToken)->getJson("/api/v1/orders/{$order->id}/tracking")->assertOk()->assertJsonPath('data.tracking_code', $shipment['tracking_code']);
        $webhook = ['tracking_code' => $shipment['tracking_code'], 'status' => 'delivered'];
        $this->postJson('/api/v1/shipping/webhook', $webhook)->assertUnauthorized()->assertJsonPath('code', 'INVALID_SIGNATURE');
        $signature = hash_hmac('sha256', json_encode($webhook), 'shipping-secret');
        $this->withHeader('X-Lume-Signature', $signature)->postJson('/api/v1/shipping/webhook', $webhook)->assertOk();
        $this->assertDatabaseHas('orders', ['id' => $order->id, 'status' => 'delivered']);
    }

    private function onlineCheckout(?string $voucher = null): array
    {
        $item = $this->cartItem(1);
        $orderId = $this->withToken($this->buyerToken)->postJson('/api/v1/orders', ['address_id' => $this->address->id, 'shipping_method' => 'standard', 'payment_method' => 'vnpay', 'voucher_code' => $voucher, 'cart_item_ids' => [$item->id]])->assertCreated()->json('data.id');
        $order = Order::findOrFail($orderId);
        $paymentId = $this->withToken($this->buyerToken)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'vnpay'])->assertCreated()->json('data.id');
        return [$order, Payment::findOrFail($paymentId)];
    }
    private function cartItem(int $quantity) { $cart = Cart::firstOrCreate(['user_id' => $this->buyer->id]); return $cart->items()->create(['product_id' => $this->product->id, 'quantity' => $quantity]); }
    private function voucher(array $overrides): Voucher { return Voucher::create([...['code' => 'SAVE', 'type' => 'platform', 'discount_type' => 'fixed', 'discount_value' => 10000, 'min_order_value' => 0, 'usage_per_user' => 1, 'used_count' => 0, 'status' => 'active', 'created_by' => $this->seller->id], ...$overrides]); }
    private function vnpPayload(Payment $payment, bool $success): array { $payload = ['vnp_Amount' => (string) ($payment->amount * 100), 'vnp_ResponseCode' => $success ? '00' : '24', 'vnp_TransactionStatus' => $success ? '00' : '02', 'vnp_TransactionNo' => 'TXN-'.$payment->id, 'vnp_TmnCode' => 'LUMETEST', 'vnp_TxnRef' => $payment->provider_request_id]; ksort($payload); $payload['vnp_SecureHash'] = hash_hmac('sha512', http_build_query($payload, '', '&', PHP_QUERY_RFC1738), 'vnpay-secret'); return $payload; }
}
