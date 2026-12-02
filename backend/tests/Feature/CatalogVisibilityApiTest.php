<?php

namespace Tests\Feature;

use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class CatalogVisibilityApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_shop_product_and_shop_products_hide_both_block_directions(): void
    {
        [$seller, $viewer] = User::factory(2)->create(['is_verified' => true]);
        $category = ProductCategory::create(['name' => 'Visibility', 'slug' => 'visibility', 'is_active' => true]);
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => 'Hidden shop', 'slug' => 'hidden-shop', 'status' => 'active']);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => 'Hidden product', 'slug' => 'hidden-product', 'price' => 1000, 'stock' => 2, 'status' => 'active']);
        $token = $this->tokenFor($viewer);

        foreach ([[$seller->id, $viewer->id], [$viewer->id, $seller->id]] as [$blockerId, $blockedId]) {
            DB::table('blocked_users')->insert(['blocker_id' => $blockerId, 'blocked_id' => $blockedId, 'created_at' => now()]);
            $this->withToken($token)->getJson("/api/v1/shops/{$shop->id}")->assertNotFound();
            $this->withToken($token)->getJson("/api/v1/products/{$product->id}")->assertNotFound();
            $this->withToken($token)->getJson("/api/v1/shops/{$shop->id}/products")->assertNotFound();
            DB::table('blocked_users')->delete();
        }
    }

    public function test_visible_catalog_details_remain_available(): void
    {
        [$seller, $viewer] = User::factory(2)->create(['is_verified' => true]);
        $category = ProductCategory::create(['name' => 'Visible', 'slug' => 'visible', 'is_active' => true]);
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => 'Visible shop', 'slug' => 'visible-shop', 'status' => 'active']);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => 'Visible product', 'slug' => 'visible-product', 'price' => 1000, 'stock' => 2, 'status' => 'active']);
        $token = $this->tokenFor($viewer);

        $this->withToken($token)->getJson("/api/v1/shops/{$shop->id}")->assertOk();
        $this->withToken($token)->getJson("/api/v1/products/{$product->id}")->assertOk();
        $this->withToken($token)->getJson("/api/v1/shops/{$shop->id}/products")->assertOk()->assertJsonPath('data.0.id', $product->id);
    }
}
