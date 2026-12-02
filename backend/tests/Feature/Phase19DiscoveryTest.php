<?php

namespace Tests\Feature;

use App\Events\NotificationCreated;
use App\Models\Post;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\SearchHistory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Tests\TestCase;

class Phase19DiscoveryTest extends TestCase
{
    use RefreshDatabase;

    public function test_search_v2_ranks_users_and_filters_blocked_private_removed_and_suspended_commerce(): void
    {
        [$viewer, $exact, $blocked, $seller] = User::factory(4)->create();
        $exact->update(['username' => 'lume19', 'display_name' => 'Exact Creator']);
        $blocked->update(['username' => 'lume19_blocked']);
        DB::table('blocked_users')->insert(['blocker_id' => $blocked->id, 'blocked_id' => $viewer->id, 'created_at' => now()]);
        $visible = Post::factory()->create(['author_id' => $exact->id, 'content' => 'Public lume19', 'visibility' => 'public']);
        Post::factory()->create(['author_id' => $exact->id, 'content' => 'Private lume19', 'visibility' => 'private']);
        Post::factory()->create(['author_id' => $exact->id, 'content' => 'Removed lume19', 'visibility' => 'public', 'removed_at' => now()]);
        [$product, $shop] = $this->product($seller, 'Lume19 Product');
        $token = $this->tokenFor($viewer);

        $all = $this->withToken($token)->getJson('/api/v1/search?q=lume19&type=all')->assertOk();
        $all->assertJsonPath('data.users.0.id', $exact->id)->assertJsonPath('data.posts.0.id', $visible->id)
            ->assertJsonPath('data.products.0.id', $product->id)->assertJsonPath('data.shops.0.id', $shop->id);
        $this->assertNotContains($blocked->id, collect($all->json('data.users'))->pluck('id'));
        $this->assertCount(1, $all->json('data.posts'));

        $shop->update(['status' => 'suspended']);
        $this->withToken($token)->getJson('/api/v1/search?q=lume19&type=products')->assertOk()->assertJsonCount(0, 'data');
        $this->withToken($token)->getJson('/api/v1/search?q=lume19&type=shops')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_search_history_is_real_deduped_and_owned(): void
    {
        [$first, $second] = User::factory(2)->create();
        $token = $this->tokenFor($first);
        $created = $this->withToken($token)->postJson('/api/v1/search/history', ['query' => '  Lume 19 ', 'search_type' => 'posts'])->assertCreated();
        $this->withToken($token)->postJson('/api/v1/search/history', ['query' => 'lume 19', 'search_type' => 'posts'])->assertCreated();
        $this->assertDatabaseCount('search_histories', 1);
        $this->withToken($token)->getJson('/api/v1/search/history')->assertOk()->assertJsonCount(1, 'data');
        $this->withToken($this->tokenFor($second))->deleteJson('/api/v1/search/history/'.$created->json('data.id'))->assertForbidden();
        $this->withToken($token)->deleteJson('/api/v1/search/history/'.$created->json('data.id'))->assertNoContent();
    }

    public function test_hashtags_normalize_sync_on_edit_and_never_leak_private_or_blocked_posts(): void
    {
        [$author, $viewer, $blockedAuthor] = User::factory(3)->create();
        $token = $this->tokenFor($author);
        $post = $this->withToken($token)->postJson('/api/v1/posts', ['content' => 'Test #Flutter #flutter #SàiGòn', 'visibility' => 'public'])->assertCreated();
        $this->assertDatabaseCount('hashtags', 2);
        $this->assertDatabaseCount('post_hashtags', 2);
        $this->withToken($token)->patchJson('/api/v1/posts/'.$post->json('data.id'), ['content' => 'Now #Flutter #Dart'])->assertOk();
        $this->assertDatabaseCount('post_hashtags', 2);
        $this->assertDatabaseHas('hashtags', ['normalized_name' => 'dart']);

        $private = $this->withToken($token)->postJson('/api/v1/posts', ['content' => 'Hidden #flutter', 'visibility' => 'private'])->assertCreated();
        DB::table('blocked_users')->insert(['blocker_id' => $blockedAuthor->id, 'blocked_id' => $viewer->id, 'created_at' => now()]);
        $blockedPost = $this->withToken($this->tokenFor($blockedAuthor))->postJson('/api/v1/posts', ['content' => 'Blocked #flutter', 'visibility' => 'public'])->assertCreated();
        $result = $this->withToken($this->tokenFor($viewer))->getJson('/api/v1/hashtags/flutter/posts?sort=recent')->assertOk();
        $ids = collect($result->json('data'))->pluck('id');
        $this->assertTrue($ids->contains($post->json('data.id')));
        $this->assertFalse($ids->contains($private->json('data.id')));
        $this->assertFalse($ids->contains($blockedPost->json('data.id')));
    }

    public function test_mentions_resolve_user_ids_notify_once_and_respect_self_and_blocks(): void
    {
        Event::fake([NotificationCreated::class]);
        [$actor, $mentioned, $blocked] = User::factory(3)->create();
        $actor->update(['username' => 'actor19']);
        $mentioned->update(['username' => 'mention19']);
        $blocked->update(['username' => 'blocked19']);
        DB::table('blocked_users')->insert(['blocker_id' => $blocked->id, 'blocked_id' => $actor->id, 'created_at' => now()]);
        $token = $this->tokenFor($actor);

        $post = $this->withToken($token)->postJson('/api/v1/posts', ['content' => 'Hi @mention19 @actor19 @blocked19', 'visibility' => 'public'])->assertCreated();
        $this->assertDatabaseHas('mentions', ['source_type' => 'post', 'source_id' => $post->json('data.id'), 'mentioned_user_id' => $mentioned->id]);
        $this->assertDatabaseMissing('mentions', ['source_id' => $post->json('data.id'), 'mentioned_user_id' => $blocked->id]);
        $this->assertDatabaseHas('notifications', ['user_id' => $mentioned->id, 'type' => 'post_mention', 'reference_id' => $post->json('data.id')]);
        $this->assertDatabaseMissing('notifications', ['user_id' => $actor->id, 'type' => 'post_mention']);
        $this->withToken($token)->patchJson('/api/v1/posts/'.$post->json('data.id'), ['content' => 'Still @mention19'])->assertOk();
        $this->assertSame(1, DB::table('notifications')->where(['user_id' => $mentioned->id, 'type' => 'post_mention'])->count());
        Event::assertDispatched(NotificationCreated::class);
    }

    public function test_repost_is_idempotent_quote_is_independent_and_original_privacy_is_rechecked(): void
    {
        [$owner, $actor, $viewer] = User::factory(3)->create();
        $original = Post::factory()->create(['author_id' => $owner->id, 'content' => 'Original', 'visibility' => 'public']);
        $token = $this->tokenFor($actor);
        $first = $this->withToken($token)->postJson("/api/v1/posts/{$original->id}/repost", [])->assertCreated();
        $second = $this->withToken($token)->postJson("/api/v1/posts/{$original->id}/repost", [])->assertCreated();
        $this->assertSame($first->json('data.id'), $second->json('data.id'));
        $this->assertDatabaseCount('posts', 2);
        $this->assertSame(1, $original->fresh()->reposts_count);

        $quote = $this->withToken($token)->postJson("/api/v1/posts/{$original->id}/quote", ['content' => 'My quote #lume19', 'visibility' => 'public'])->assertCreated();
        $this->assertSame('quote', $quote->json('data.post_type'));
        $this->assertSame(2, $original->fresh()->reposts_count);
        $original->update(['visibility' => 'private']);
        $this->withToken($this->tokenFor($viewer))->getJson('/api/v1/posts/'.$first->json('data.id'))->assertOk()->assertJsonPath('data.original_available', false)->assertJsonPath('data.original_post', null);
        $this->withToken($token)->deleteJson("/api/v1/posts/{$original->id}/repost")->assertNoContent();
        $this->assertDatabaseHas('posts', ['id' => $original->id]);
        $this->assertDatabaseMissing('posts', ['id' => $first->json('data.id')]);
        $this->assertSame(1, $original->fresh()->reposts_count);
    }

    public function test_post_can_be_shared_into_chat_without_copying_media_and_preview_obeys_privacy(): void
    {
        [$sender, $recipient, $owner] = User::factory(3)->create();
        $post = Post::factory()->create(['author_id' => $owner->id, 'content' => 'Chat preview', 'visibility' => 'public']);
        $token = $this->tokenFor($sender);
        $conversation = $this->withToken($token)->postJson('/api/v1/conversations', ['type' => 'direct', 'member_ids' => [$recipient->id]])->assertCreated();
        $message = $this->withToken($token)->postJson('/api/v1/conversations/'.$conversation->json('data.id').'/messages', ['type' => 'post', 'shared_post_id' => $post->id])->assertCreated();
        $message->assertJsonPath('data.shared_post.id', $post->id)->assertJsonPath('data.shared_post_available', true);
        $this->assertDatabaseHas('messages', ['id' => $message->json('data.id'), 'shared_post_id' => $post->id, 'media_id' => null]);
        $post->update(['visibility' => 'private']);
        $this->withToken($this->tokenFor($recipient))->getJson('/api/v1/conversations/'.$conversation->json('data.id').'/messages')->assertOk()->assertJsonPath('data.0.shared_post_available', false)->assertJsonPath('data.0.shared_post', null);
    }

    private function product(User $seller, string $name): array
    {
        $seller->update(['is_verified' => true]);
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => 'Lume19 Shop', 'slug' => 'lume19-shop-'.$seller->id, 'rating' => 4.8, 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Discovery', 'slug' => 'discovery-'.$seller->id, 'sort_order' => 0, 'is_active' => true]);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => $name, 'slug' => 'lume19-product-'.$seller->id, 'description' => 'Discovery', 'price' => 100000, 'stock' => 5, 'sold_count' => 2, 'rating' => 4.5, 'status' => 'active']);
        return [$product, $shop];
    }
}
