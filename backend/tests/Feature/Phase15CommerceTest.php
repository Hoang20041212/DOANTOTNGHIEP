<?php

namespace Tests\Feature;

use App\Models\Address;
use App\Models\Cart;
use App\Models\Order;
use App\Models\PostMedia;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class Phase15CommerceTest extends TestCase
{
    use RefreshDatabase;

    public function test_verified_gate_and_product_idor_are_enforced_by_api(): void
    {
        $unverified = User::factory()->create(['is_verified' => false]);
        $this->withToken($this->tokenFor($unverified))->postJson('/api/v1/shops', ['name' => 'Blocked Shop'])
            ->assertForbidden()->assertJsonPath('code', 'VERIFIED_ACCOUNT_REQUIRED');
        $this->withToken($this->tokenFor($unverified))->postJson('/api/v1/products', $this->productPayload())
            ->assertForbidden()->assertJsonPath('code', 'VERIFIED_ACCOUNT_REQUIRED');

        $seller = User::factory()->create(['is_verified' => true]);
        $token = $this->tokenFor($seller);
        $shopId = $this->withToken($token)->postJson('/api/v1/shops', ['name' => 'Phase 15 Shop'])
            ->assertCreated()->assertJsonPath('data.owner.id', $seller->id)->json('data.id');
        $productId = $this->withToken($token)->postJson('/api/v1/products', $this->productPayload())
            ->assertCreated()->assertJsonPath('data.stock', 2)->json('data.id');
        $this->assertDatabaseHas('products', ['id' => $productId, 'shop_id' => $shopId, 'price' => 125000]);

        $media = PostMedia::create([
            'user_id' => $seller->id, 'type' => 'image', 'provider' => 'cloudinary',
            'public_id' => 'phase15/test', 'url' => 'https://example.test/product.png',
            'mime_type' => 'image/png', 'size' => 1024, 'status' => 'temporary',
        ]);
        $mediaProduct = $this->withToken($token)->postJson('/api/v1/products', [
            ...$this->productPayload(), 'name' => 'Sản phẩm có ảnh',
            'media_ids' => [$media->id], 'primary_media_id' => $media->id,
        ])->assertCreated()->assertJsonPath('data.media.0.id', $media->id)->json('data.id');
        $this->assertDatabaseHas('product_media', ['product_id' => $mediaProduct, 'media_id' => $media->id, 'sort_order' => 0]);
        $this->assertDatabaseHas('post_media', ['id' => $media->id, 'status' => 'attached_product']);

        $attacker = User::factory()->create(['is_verified' => true]);
        Shop::create(['owner_user_id' => $attacker->id, 'name' => 'Other Shop', 'slug' => 'other-shop', 'status' => 'active']);
        $this->withToken($this->tokenFor($attacker))->patchJson('/api/v1/products/'.$productId, ['price' => 1])->assertNotFound();
        $this->assertDatabaseHas('products', ['id' => $productId, 'price' => 125000]);
    }

    public function test_multi_shop_checkout_creates_one_order_per_shop_atomically(): void
    {
        $buyer = User::factory()->create();
        $category = $this->category();
        [$firstShop, $firstProduct] = $this->sellerProduct($category, 'one', 2, 100000);
        [$secondShop, $secondProduct] = $this->sellerProduct($category, 'two', 3, 200000);
        $cart = Cart::create(['user_id' => $buyer->id]);
        $firstItem = $cart->items()->create(['product_id' => $firstProduct->id, 'quantity' => 1]);
        $secondItem = $cart->items()->create(['product_id' => $secondProduct->id, 'quantity' => 2]);
        $address = Address::create(['user_id' => $buyer->id, ...$this->addressPayload(), 'is_default' => true]);

        $response = $this->withToken($this->tokenFor($buyer))->postJson('/api/v1/orders', [
            'address_id' => $address->id, 'shipping_method' => 'standard', 'payment_method' => 'cod',
            'cart_item_ids' => [$firstItem->id, $secondItem->id],
        ])->assertCreated()->assertJsonCount(2, 'data.checkout_orders');

        $this->assertDatabaseCount('orders', 2);
        $this->assertDatabaseHas('orders', ['shop_id' => $firstShop->id, 'subtotal' => 100000, 'total_amount' => 130000]);
        $this->assertDatabaseHas('orders', ['shop_id' => $secondShop->id, 'subtotal' => 400000, 'total_amount' => 430000]);
        $this->assertDatabaseHas('products', ['id' => $firstProduct->id, 'stock' => 1]);
        $this->assertDatabaseHas('products', ['id' => $secondProduct->id, 'stock' => 1]);
        $this->assertDatabaseCount('cart_items', 0);
        $this->assertNotEmpty($response->json('data.id'));
    }

    public function test_seller_order_scope_workflow_and_single_stock_restore(): void
    {
        $buyer = User::factory()->create();
        $category = $this->category();
        [$shop, $product] = $this->sellerProduct($category, 'workflow', 2, 150000);
        $seller = $shop->owner;
        $order = $this->checkout($buyer, $product);
        $sellerToken = $this->tokenFor($seller);

        $this->withToken($sellerToken)->getJson('/api/v1/seller/orders')->assertOk()->assertJsonPath('data.0.id', $order->id);
        $this->withToken($sellerToken)->patchJson('/api/v1/seller/orders/'.$order->id.'/status', ['status' => 'shipping'])
            ->assertStatus(422)->assertJsonPath('code', 'INVALID_ORDER_STATUS_TRANSITION');
        foreach (['confirmed', 'processing'] as $status) {
            $this->withToken($sellerToken)->patchJson('/api/v1/seller/orders/'.$order->id.'/status', ['status' => $status])
                ->assertOk()->assertJsonPath('data.status', $status);
        }
        $this->withToken($sellerToken)->patchJson('/api/v1/seller/orders/'.$order->id.'/status', ['status' => 'cancelled'])
            ->assertStatus(422);
        $this->withToken($sellerToken)->patchJson('/api/v1/seller/orders/'.$order->id.'/status', ['status' => 'cancelled', 'reason' => 'Không thể giao hàng'])
            ->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->assertDatabaseHas('products', ['id' => $product->id, 'stock' => 2]);
        $this->withToken($sellerToken)->patchJson('/api/v1/seller/orders/'.$order->id.'/status', ['status' => 'cancelled', 'reason' => 'again'])
            ->assertStatus(422);
        $this->assertDatabaseHas('products', ['id' => $product->id, 'stock' => 2]);

        $otherSeller = User::factory()->create(['is_verified' => true]);
        Shop::create(['owner_user_id' => $otherSeller->id, 'name' => 'No Access', 'slug' => 'no-access', 'status' => 'active']);
        $this->withToken($this->tokenFor($otherSeller))->getJson('/api/v1/seller/orders/'.$order->id)->assertNotFound();
    }

    public function test_competing_checkouts_cannot_make_stock_negative(): void
    {
        $category = $this->category();
        [, $product] = $this->sellerProduct($category, 'race', 1, 175000);
        $buyers = User::factory()->count(2)->create();
        $requests = [];
        foreach ($buyers as $buyer) {
            $cart = Cart::create(['user_id' => $buyer->id]);
            $item = $cart->items()->create(['product_id' => $product->id, 'quantity' => 1]);
            $address = Address::create(['user_id' => $buyer->id, ...$this->addressPayload(), 'is_default' => true]);
            $requests[] = [$buyer, $address, $item];
        }

        [$winner, $winnerAddress, $winnerItem] = $requests[0];
        $this->withToken($this->tokenFor($winner))->postJson('/api/v1/orders', [
            'address_id' => $winnerAddress->id, 'shipping_method' => 'standard',
            'payment_method' => 'cod', 'cart_item_ids' => [$winnerItem->id],
        ])->assertCreated();

        [$loser, $loserAddress, $loserItem] = $requests[1];
        $this->withToken($this->tokenFor($loser))->postJson('/api/v1/orders', [
            'address_id' => $loserAddress->id, 'shipping_method' => 'standard',
            'payment_method' => 'cod', 'cart_item_ids' => [$loserItem->id],
        ])->assertStatus(422)->assertJsonPath('code', 'OUT_OF_STOCK');

        $this->assertDatabaseHas('products', ['id' => $product->id, 'stock' => 0]);
        $this->assertDatabaseCount('orders', 1);
    }

    private function checkout(User $buyer, Product $product): Order
    {
        $cart = Cart::create(['user_id' => $buyer->id]);
        $item = $cart->items()->create(['product_id' => $product->id, 'quantity' => 1]);
        $address = Address::create(['user_id' => $buyer->id, ...$this->addressPayload(), 'is_default' => true]);
        $id = $this->withToken($this->tokenFor($buyer))->postJson('/api/v1/orders', [
            'address_id' => $address->id, 'shipping_method' => 'standard', 'payment_method' => 'cod', 'cart_item_ids' => [$item->id],
        ])->assertCreated()->json('data.id');
        return Order::findOrFail($id);
    }

    private function sellerProduct(ProductCategory $category, string $slug, int $stock, int $price): array
    {
        $seller = User::factory()->create(['is_verified' => true]);
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => "Shop {$slug}", 'slug' => "shop-{$slug}", 'status' => 'active']);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => "Product {$slug}", 'slug' => "product-{$slug}", 'price' => $price, 'stock' => $stock, 'status' => 'active']);
        return [$shop->load('owner'), $product];
    }

    private function category(): ProductCategory
    {
        return ProductCategory::firstOrCreate(['slug' => 'phase-15'], ['name' => 'Phase 15', 'is_active' => true]);
    }

    private function productPayload(): array
    {
        return ['category_id' => $this->category()->id, 'name' => 'Sản phẩm Phase 15', 'description' => 'Hàng thật', 'price' => 125000, 'stock' => 2, 'status' => 'active'];
    }

    private function addressPayload(): array
    {
        return ['receiver_name' => 'Buyer', 'phone' => '0901234567', 'province' => 'HCM', 'district' => '1', 'ward' => 'Bến Nghé', 'address_line' => '1 Lume'];
    }
}
