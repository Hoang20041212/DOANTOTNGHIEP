<?php

namespace Tests\Feature;

use App\Models\Address;
use App\Models\Cart;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CommerceApiTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private User $other;

    private Product $product;

    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        $this->other = User::factory()->create(['is_verified' => true]);
        $this->token = $this->tokenFor($this->user);
        $shop = Shop::create(['owner_user_id' => $this->other->id, 'name' => 'Test Shop', 'slug' => 'test-shop', 'rating' => 4.8, 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Công nghệ', 'slug' => 'cong-nghe', 'sort_order' => 0, 'is_active' => true]);
        $this->product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => 'Tai nghe Lume', 'slug' => 'tai-nghe-lume', 'description' => 'Âm thanh tốt', 'price' => 289000, 'original_price' => 349000, 'stock' => 5, 'sold_count' => 2, 'rating' => 4.7, 'status' => 'active']);
    }

    public function test_category_product_search_filter_sort_and_detail_contracts(): void
    {
        $this->withToken($this->token)->getJson('/api/v1/shop/categories')->assertOk()->assertJsonPath('data.0.slug', 'cong-nghe');
        $this->withToken($this->token)->getJson('/api/v1/products?q=Tai&category=cong-nghe&sort=price_asc')->assertOk()->assertJsonPath('data.0.id', $this->product->id)->assertJsonStructure(['meta' => ['next_cursor', 'has_more']]);
        $this->withToken($this->token)->getJson('/api/v1/products/'.$this->product->id)->assertOk()->assertJsonPath('data.shop.owner.id', $this->other->id)->assertJsonPath('data.price', 289000);
    }

    public function test_favorite_and_unfavorite_are_persistent_and_idempotent(): void
    {
        $url = '/api/v1/products/'.$this->product->id.'/favorite';
        $this->withToken($this->token)->postJson($url)->assertOk()->assertJsonPath('data.is_favorite', true);
        $this->withToken($this->token)->postJson($url)->assertOk();
        $this->assertDatabaseCount('product_favorites', 1);
        $this->withToken($this->token)->deleteJson($url)->assertOk();
        $this->assertDatabaseCount('product_favorites', 0);
    }

    public function test_cart_load_add_duplicate_update_remove_and_totals(): void
    {
        $this->withToken($this->token)->getJson('/api/v1/cart')->assertOk()->assertJsonPath('data.subtotal', 0);
        $response = $this->withToken($this->token)->postJson('/api/v1/cart/items', ['product_id' => $this->product->id, 'quantity' => 1])->assertCreated()->assertJsonPath('data.subtotal', 289000);
        $this->withToken($this->token)->postJson('/api/v1/cart/items', ['product_id' => $this->product->id, 'quantity' => 1])->assertCreated()->assertJsonPath('data.item_count', 2);
        $this->assertDatabaseCount('cart_items', 1);
        $itemId = $response->json('data.items.0.id');
        $this->withToken($this->token)->patchJson('/api/v1/cart/items/'.$itemId, ['quantity' => 3])->assertOk()->assertJsonPath('data.subtotal', 867000);
        $this->withToken($this->token)->deleteJson('/api/v1/cart/items/'.$itemId)->assertOk()->assertJsonPath('data.item_count', 0);
    }

    public function test_cart_rejects_stock_and_other_users_item(): void
    {
        $this->withToken($this->token)->postJson('/api/v1/cart/items', ['product_id' => $this->product->id, 'quantity' => 6])->assertStatus(422)->assertJsonPath('code', 'OUT_OF_STOCK');
        $cart = Cart::create(['user_id' => $this->other->id]);
        $item = $cart->items()->create(['product_id' => $this->product->id, 'quantity' => 1]);
        $this->withToken($this->token)->patchJson('/api/v1/cart/items/'.$item->id, ['quantity' => 2])->assertNotFound();
    }

    public function test_address_crud_default_and_ownership(): void
    {
        $payload = $this->addressPayload();
        $id = $this->withToken($this->token)->postJson('/api/v1/addresses', $payload)->assertCreated()->assertJsonPath('data.is_default', true)->json('data.id');
        $this->withToken($this->token)->getJson('/api/v1/addresses')->assertOk()->assertJsonCount(1, 'data');
        $this->withToken($this->token)->patchJson('/api/v1/addresses/'.$id, [...$payload, 'receiver_name' => 'Tên mới'])->assertOk()->assertJsonPath('data.receiver_name', 'Tên mới');
        $foreign = Address::create(['user_id' => $this->other->id, ...$payload]);
        $this->withToken($this->token)->deleteJson('/api/v1/addresses/'.$foreign->id)->assertNotFound();
        $this->withToken($this->token)->deleteJson('/api/v1/addresses/'.$id)->assertOk();
    }

    public function test_create_order_snapshots_totals_decreases_stock_and_removes_cart(): void
    {
        [$address, $item] = $this->checkoutFixture(2);
        $response = $this->withToken($this->token)->postJson('/api/v1/orders', ['address_id' => $address->id, 'shipping_method' => 'standard', 'payment_method' => 'cod', 'cart_item_ids' => [$item->id]])->assertCreated();
        $response->assertJsonPath('data.subtotal', 578000)->assertJsonPath('data.shipping_fee', 30000)->assertJsonPath('data.total_amount', 608000)->assertJsonPath('data.items.0.product_name', 'Tai nghe Lume')->assertJsonPath('data.payment_status', 'pending');
        $this->assertMatchesRegularExpression('/^LUME-[A-Z0-9]{8}$/', $response->json('data.order_code'));
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 3, 'sold_count' => 4]);
        $this->assertDatabaseMissing('cart_items', ['id' => $item->id]);
        $this->assertDatabaseHas('payments', ['order_id' => $response->json('data.id'), 'provider' => 'cod', 'status' => 'pending']);
    }

    public function test_order_failure_rolls_back_all_changes_and_prevents_oversell(): void
    {
        $this->product->update(['stock' => 1]);
        [$address, $item] = $this->checkoutFixture(2);
        $this->withToken($this->token)->postJson('/api/v1/orders', ['address_id' => $address->id, 'shipping_method' => 'express', 'payment_method' => 'momo', 'cart_item_ids' => [$item->id]])->assertStatus(422)->assertJsonPath('code', 'OUT_OF_STOCK');
        $this->assertDatabaseCount('orders', 0);
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 1]);
        $this->assertDatabaseHas('cart_items', ['id' => $item->id]);
    }

    public function test_order_list_detail_authorization_cancel_and_stock_restore(): void
    {
        [$address, $item] = $this->checkoutFixture(1);
        $order = $this->withToken($this->token)->postJson('/api/v1/orders', ['address_id' => $address->id, 'shipping_method' => 'standard', 'payment_method' => 'vnpay', 'cart_item_ids' => [$item->id]])->json('data');
        $this->withToken($this->token)->getJson('/api/v1/orders')->assertOk()->assertJsonPath('data.0.item_count', 1);
        $this->withToken($this->token)->getJson('/api/v1/orders/'.$order['id'])->assertOk()->assertJsonPath('data.items.0.unit_price', 289000);
        $this->withToken($this->tokenFor($this->other))->getJson('/api/v1/orders/'.$order['id'])->assertNotFound();
        $this->withToken($this->token)->postJson('/api/v1/orders/'.$order['id'].'/cancel')->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->assertDatabaseHas('products', ['id' => $this->product->id, 'stock' => 5]);
        $this->withToken($this->token)->postJson('/api/v1/orders/'.$order['id'].'/cancel')->assertStatus(422)->assertJsonPath('code', 'ORDER_NOT_CANCELLABLE');
    }

    private function checkoutFixture(int $quantity): array
    {
        $address = Address::create(['user_id' => $this->user->id, ...$this->addressPayload(), 'is_default' => true]);
        $cart = Cart::create(['user_id' => $this->user->id]);
        $item = $cart->items()->create(['product_id' => $this->product->id, 'quantity' => $quantity]);

        return [$address, $item];
    }

    private function addressPayload(): array
    {
        return ['receiver_name' => 'Lume Demo', 'phone' => '0901234567', 'province' => 'TP Hồ Chí Minh', 'district' => 'Quận 1', 'ward' => 'Bến Nghé', 'address_line' => '1 Nguyễn Huệ'];
    }
}
