<?php

namespace Tests\Feature;

use App\Models\Post;
use App\Models\PostMedia;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ExploreApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_explore_aggregates_real_posts_products_topics_and_creators(): void
    {
        [$viewer, $author, $seller] = User::factory(3)->create();
        Post::factory()->create(['author_id' => $author->id, 'content' => 'Phase13 Explore Test #dalat', 'visibility' => 'public']);
        $product = $this->product($seller, 'Máy ảnh Đà Lạt');

        $response = $this->withToken($this->tokenFor($viewer))->getJson('/api/v1/explore')->assertOk()
            ->assertJsonPath('meta.ranking', 'Explore Ranking v1 - heuristic')
            ->assertJsonStructure(['data' => ['trending_topics', 'suggested_creators', 'content'], 'meta' => ['next_cursor', 'has_more']]);

        $keys = collect($response->json('data.content'))->map(fn (array $item) => $item['type'].':'.$item['id']);
        $this->assertTrue($keys->contains('product:'.$product->id));
        $this->assertNotEmpty($response->json('data.trending_topics'));
        $this->assertNotContains($viewer->id, collect($response->json('data.suggested_creators'))->pluck('id'));
    }

    public function test_explore_and_search_enforce_private_and_follower_visibility(): void
    {
        [$viewer, $followed, $stranger] = User::factory(3)->create();
        $viewer->following()->attach($followed->id, ['created_at' => now()]);
        $allowed = Post::factory()->create(['author_id' => $followed->id, 'content' => 'Lume visibility keyword', 'visibility' => 'followers']);
        $private = Post::factory()->create(['author_id' => $stranger->id, 'content' => 'Lume visibility keyword', 'visibility' => 'private']);

        $token = $this->tokenFor($viewer);
        $exploreIds = collect($this->withToken($token)->getJson('/api/v1/explore')->assertOk()->json('data.content'))->whereIn('type', ['post', 'video'])->pluck('id');
        $searchIds = collect($this->withToken($token)->getJson('/api/v1/search?q=visibility&type=posts')->assertOk()->json('data'))->pluck('id');
        $this->assertTrue($exploreIds->contains($allowed->id));
        $this->assertFalse($exploreIds->contains($private->id));
        $this->assertTrue($searchIds->contains($allowed->id));
        $this->assertFalse($searchIds->contains($private->id));
    }

    public function test_suggested_creators_excludes_current_user_and_existing_follows(): void
    {
        [$viewer, $followed, $candidate] = User::factory(3)->create();
        $viewer->following()->attach($followed->id, ['created_at' => now()]);
        Post::factory()->create(['author_id' => $candidate->id, 'visibility' => 'public']);
        $ids = collect($this->withToken($this->tokenFor($viewer))->getJson('/api/v1/explore')->assertOk()->json('data.suggested_creators'))->pluck('id');
        $this->assertFalse($ids->contains($viewer->id));
        $this->assertFalse($ids->contains($followed->id));
        $this->assertTrue($ids->contains($candidate->id));
    }

    public function test_search_users_posts_products_all_validation_and_pagination(): void
    {
        [$viewer, $author, $seller] = User::factory(3)->create();
        $author->update(['username' => 'dalat_creator', 'display_name' => 'Đà Lạt Creator']);
        Post::factory(3)->create(['author_id' => $author->id, 'content' => 'Đà Lạt mùa thu', 'visibility' => 'public']);
        $product = $this->product($seller, 'Áo Đà Lạt');
        $token = $this->tokenFor($viewer);

        $this->withToken($token)->getJson('/api/v1/search?q=Đà%20Lạt&type=all')->assertOk()
            ->assertJsonPath('data.users.0.id', $author->id)->assertJsonPath('data.products.0.id', $product->id)
            ->assertJsonStructure(['data' => ['users', 'posts', 'products', 'has_more']]);
        $first = $this->withToken($token)->getJson('/api/v1/search?q=mùa&type=posts&limit=2')->assertOk()->assertJsonCount(2, 'data')->assertJsonPath('meta.has_more', true);
        $this->withToken($token)->getJson('/api/v1/search?q=mùa&type=posts&limit=2&cursor='.urlencode($first->json('meta.next_cursor')))->assertOk()->assertJsonCount(1, 'data');
        $this->withToken($token)->getJson('/api/v1/search?q=&type=all')->assertUnprocessable();
        $this->withHeader('Authorization', '')->getJson('/api/v1/explore')->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
    }

    public function test_video_shop_and_category_filters_use_real_data(): void
    {
        [$viewer, $author, $seller] = User::factory(3)->create();
        $video = Post::factory()->create(['author_id' => $author->id, 'content' => 'Video công nghệ', 'visibility' => 'public']);
        PostMedia::create(['user_id' => $author->id, 'post_id' => $video->id, 'type' => 'video', 'url' => 'https://example.test/video.mp4', 'thumbnail_url' => 'https://example.test/video.jpg', 'status' => 'attached_post']);
        $this->product($seller, 'Laptop công nghệ');
        $token = $this->tokenFor($viewer);

        $videoItems = $this->withToken($token)->getJson('/api/v1/explore?category=video')->assertOk()->json('data.content');
        $this->assertNotEmpty($videoItems);
        $this->assertTrue(collect($videoItems)->every(fn (array $item) => $item['type'] === 'video'));
        $shopItems = $this->withToken($token)->getJson('/api/v1/explore?category=shop')->assertOk()->json('data.content');
        $this->assertTrue(collect($shopItems)->every(fn (array $item) => $item['type'] === 'product'));
        $this->assertNotEmpty($this->withToken($token)->getJson('/api/v1/explore?category=technology')->assertOk()->json('data.content'));
    }

    private function product(User $seller, string $name): Product
    {
        $seller->update(['is_verified' => true, 'account_status' => 'active']);
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => 'Explore Shop', 'slug' => 'explore-shop-'.$seller->id, 'rating' => 4.8, 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Công nghệ', 'slug' => 'technology-'.$seller->id, 'sort_order' => 0, 'is_active' => true]);

        return Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => $name, 'slug' => 'product-'.strtolower($seller->id), 'description' => 'Sản phẩm Đà Lạt công nghệ', 'price' => 250000, 'stock' => 10, 'sold_count' => 4, 'rating' => 4.5, 'status' => 'active']);
    }
}
