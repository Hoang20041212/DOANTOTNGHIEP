<?php

namespace Tests\Feature;

use App\Enums\PaymentStatus;
use App\Models\Notification;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use App\Services\PaymentService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class PaymentApiTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private User $other;

    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        $this->other = User::factory()->create();
        $this->token = $this->tokenFor($this->user);
        config()->set([
            'services.payment.timeout_minutes' => 15,
            'services.momo.partner_code' => 'MOMO_TEST',
            'services.momo.access_key' => 'access-test',
            'services.momo.secret_key' => 'secret-test',
            'services.momo.endpoint' => 'https://momo.test/v2/gateway/api/create',
            'services.momo.return_url' => 'https://lume.test/api/v1/payments/return',
            'services.momo.ipn_url' => 'https://lume.test/api/v1/payments/momo/ipn',
            'services.vnpay.tmn_code' => 'LUMETEST',
            'services.vnpay.hash_secret' => 'vnpay-secret',
            'services.vnpay.payment_url' => 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html',
            'services.vnpay.return_url' => 'https://lume.test/api/v1/payments/return',
        ]);
    }

    public function test_create_momo_payment_uses_server_amount_and_persists_gateway_result(): void
    {
        Http::fake(fn ($request) => Http::response([
            'resultCode' => 0,
            'requestId' => $request['requestId'],
            'orderId' => $request['orderId'],
            'amount' => $request['amount'],
            'payUrl' => 'https://momo.test/pay/one',
        ]));
        $order = $this->order('momo', 608000);

        $response = $this->withToken($this->token)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'momo', 'amount' => 1])
            ->assertCreated()->assertJsonPath('data.amount', 608000)->assertJsonPath('data.status', 'processing')
            ->assertJsonPath('data.payment_url', 'https://momo.test/pay/one');

        $this->assertDatabaseHas('payments', ['id' => $response->json('data.id'), 'order_id' => $order->id, 'amount' => 608000, 'status' => 'processing']);
        Http::assertSent(fn ($request) => (int) $request['amount'] === 608000 && $request['requestType'] === 'captureWallet' && ! empty($request['signature']));
    }

    public function test_create_vnpay_payment_builds_signed_url_and_allows_multiple_attempts(): void
    {
        $order = $this->order('vnpay', 120000);
        $first = $this->withToken($this->token)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'vnpay'])
            ->assertCreated()->assertJsonPath('data.amount', 120000)->json('data');
        Payment::query()->findOrFail($first['id'])->update(['status' => PaymentStatus::Failed, 'failed_at' => now()]);
        $second = $this->withToken($this->token)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'vnpay'])
            ->assertCreated()->json('data');

        $this->assertStringContainsString('vnp_Amount=12000000', $first['payment_url']);
        $this->assertStringContainsString('vnp_SecureHash=', $first['payment_url']);
        $this->assertNotSame($first['id'], $second['id']);
        $this->assertDatabaseCount('payments', 2);
    }

    public function test_payment_creation_validates_owner_provider_and_paid_order(): void
    {
        $order = $this->order('momo', 100000);
        $this->withToken($this->tokenFor($this->other))->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'momo'])->assertNotFound();
        $this->withToken($this->token)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'stripe'])->assertStatus(422);
        $order->update(['payment_status' => 'paid']);
        $this->withToken($this->token)->postJson("/api/v1/orders/{$order->id}/payments", ['provider' => 'momo'])->assertStatus(409)->assertJsonPath('code', 'ORDER_ALREADY_PAID');
    }

    public function test_valid_momo_ipn_marks_paid_and_duplicate_is_idempotent(): void
    {
        [$payment, $payload] = $this->momoPaymentAndCallback();
        $this->postJson('/api/v1/payments/momo/ipn', $payload)->assertOk()->assertJsonPath('resultCode', 0);
        $this->postJson('/api/v1/payments/momo/ipn', $payload)->assertOk();

        $this->assertDatabaseHas('payments', ['id' => $payment->id, 'status' => 'paid', 'provider_transaction_id' => '4088878653']);
        $this->assertDatabaseHas('orders', ['id' => $payment->order_id, 'payment_status' => 'paid', 'status' => 'confirmed']);
        $this->assertSame(1, Notification::query()->where('type', 'payment_success')->count());
    }

    public function test_momo_ipn_rejects_invalid_signature_and_wrong_amount(): void
    {
        [$payment, $payload] = $this->momoPaymentAndCallback();
        $this->postJson('/api/v1/payments/momo/ipn', [...$payload, 'signature' => 'bad'])->assertStatus(400)->assertJsonPath('code', 'INVALID_SIGNATURE');
        $wrong = [...$payload, 'amount' => $payload['amount'] + 1];
        $wrong['signature'] = $this->momoSignature($wrong);
        $this->postJson('/api/v1/payments/momo/ipn', $wrong)->assertStatus(422)->assertJsonPath('code', 'AMOUNT_MISMATCH');
        $this->assertDatabaseHas('payments', ['id' => $payment->id, 'status' => 'processing']);
    }

    public function test_vnpay_ipn_verifies_hash_amount_and_is_idempotent(): void
    {
        $order = $this->order('vnpay', 150000);
        $payment = Payment::create(['order_id' => $order->id, 'provider' => 'vnpay', 'provider_request_id' => 'REF123', 'amount' => 150000, 'status' => 'processing']);
        $payload = ['vnp_Amount' => '15000000', 'vnp_ResponseCode' => '00', 'vnp_TransactionStatus' => '00', 'vnp_TransactionNo' => '998877', 'vnp_TmnCode' => 'LUMETEST', 'vnp_TxnRef' => 'REF123'];
        $payload['vnp_SecureHash'] = $this->vnpaySignature($payload);
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($payload))->assertOk()->assertJsonPath('RspCode', '00');
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($payload))->assertOk()->assertJsonPath('RspCode', '00');
        $this->assertDatabaseHas('payments', ['id' => $payment->id, 'status' => 'paid']);
        $this->assertSame(1, Notification::query()->where('type', 'payment_success')->count());

        $invalid = [...$payload, 'vnp_SecureHash' => 'bad'];
        $this->getJson('/api/v1/payments/vnpay/ipn?'.http_build_query($invalid))->assertOk()->assertJsonPath('RspCode', '97');
    }

    public function test_expiry_restores_reserved_stock_once(): void
    {
        $shop = Shop::create(['owner_user_id' => $this->other->id, 'name' => 'Shop', 'slug' => 'shop', 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Tech', 'slug' => 'tech', 'is_active' => true]);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => 'Item', 'slug' => 'item', 'price' => 100000, 'stock' => 3, 'sold_count' => 2, 'status' => 'active']);
        $order = $this->order('momo', 200000);
        $order->items()->create(['product_id' => $product->id, 'shop_id' => $shop->id, 'product_name' => 'Item', 'unit_price' => 100000, 'quantity' => 2, 'total_price' => 200000]);
        Payment::create(['order_id' => $order->id, 'provider' => 'momo', 'provider_request_id' => 'expired', 'amount' => 200000, 'status' => 'processing', 'expires_at' => now()->subMinute()]);

        $this->assertSame(1, app(PaymentService::class)->expirePending());
        $this->assertSame(0, app(PaymentService::class)->expirePending());
        $this->assertDatabaseHas('products', ['id' => $product->id, 'stock' => 5, 'sold_count' => 0]);
        $this->assertDatabaseHas('orders', ['id' => $order->id, 'status' => 'cancelled', 'payment_status' => 'failed']);
        $this->assertDatabaseHas('payments', ['provider_request_id' => 'expired', 'status' => 'expired']);
    }

    private function order(string $method, int $amount): Order
    {
        return Order::create([
            'user_id' => $this->user->id, 'order_code' => 'LUME-'.strtoupper(substr(uniqid(), -8)),
            'status' => 'pending', 'subtotal' => $amount, 'shipping_fee' => 0, 'discount_amount' => 0,
            'total_amount' => $amount, 'shipping_address_snapshot' => [], 'shipping_method' => 'standard',
            'payment_method' => $method, 'payment_status' => 'pending',
        ]);
    }

    private function momoPaymentAndCallback(): array
    {
        $order = $this->order('momo', 200000);
        $payment = Payment::create(['order_id' => $order->id, 'provider' => 'momo', 'provider_request_id' => 'REQ123', 'amount' => 200000, 'status' => 'processing']);
        $payment->update(['raw_response' => ['gateway_order_id' => 'LUME_'.$payment->id]]);
        $payload = ['partnerCode' => 'MOMO_TEST', 'orderId' => 'LUME_'.$payment->id, 'requestId' => 'REQ123', 'amount' => 200000, 'orderInfo' => 'Thanh toan', 'orderType' => 'momo_wallet', 'transId' => 4088878653, 'resultCode' => 0, 'message' => 'Successful.', 'payType' => 'qr', 'responseTime' => 1721720663942, 'extraData' => ''];
        $payload['signature'] = $this->momoSignature($payload);

        return [$payment, $payload];
    }

    private function momoSignature(array $payload): string
    {
        $raw = 'accessKey=access-test&amount='.$payload['amount'].'&extraData='.$payload['extraData'].'&message='.$payload['message'].'&orderId='.$payload['orderId'].'&orderInfo='.$payload['orderInfo'].'&orderType='.$payload['orderType'].'&partnerCode='.$payload['partnerCode'].'&payType='.$payload['payType'].'&requestId='.$payload['requestId'].'&responseTime='.$payload['responseTime'].'&resultCode='.$payload['resultCode'].'&transId='.$payload['transId'];

        return hash_hmac('sha256', $raw, 'secret-test');
    }

    private function vnpaySignature(array $payload): string
    {
        unset($payload['vnp_SecureHash'], $payload['vnp_SecureHashType']);
        ksort($payload);

        return hash_hmac('sha512', http_build_query($payload, '', '&', PHP_QUERY_RFC1738), 'vnpay-secret');
    }
}
