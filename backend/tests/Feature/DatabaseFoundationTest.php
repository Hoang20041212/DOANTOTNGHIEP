<?php

namespace Tests\Feature;

use App\Models\Post;
use App\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class DatabaseFoundationTest extends TestCase
{
    use RefreshDatabase;

    public function test_seed_creates_required_demo_dataset(): void
    {
        $this->seed();
        $this->assertDatabaseCount('users', 10);
        $this->assertDatabaseCount('posts', 30);
        $this->assertDatabaseCount('follows', 20);
        $this->assertDatabaseCount('comments', 40);
        $this->assertDatabaseCount('post_likes', 60);
        $this->assertDatabaseCount('moments', 10);
        $this->assertDatabaseCount('shops', 7);
        $this->assertDatabaseCount('product_categories', 8);
        $this->assertDatabaseCount('products', 30);
        $this->assertDatabaseHas('users', ['email' => 'demo@lume.vn', 'username' => 'demo']);
    }

    public function test_ulids_are_used_for_domain_primary_keys(): void
    {
        $user = User::factory()->create();
        $post = Post::factory()->create(['author_id' => $user->id]);
        $this->assertMatchesRegularExpression('/^[0-9A-HJKMNP-TV-Z]{26}$/i', $user->id);
        $this->assertMatchesRegularExpression('/^[0-9A-HJKMNP-TV-Z]{26}$/i', $post->id);
    }

    public function test_unique_follow_constraint_prevents_duplicates(): void
    {
        [$a, $b] = User::factory(2)->create();
        DB::table('follows')->insert(['follower_id' => $a->id, 'following_id' => $b->id, 'created_at' => now()]);
        $this->expectException(QueryException::class);
        DB::table('follows')->insert(['follower_id' => $a->id, 'following_id' => $b->id, 'created_at' => now()]);
    }

    public function test_unique_like_and_save_constraints_prevent_duplicates(): void
    {
        $user = User::factory()->create();
        $post = Post::factory()->create();
        DB::table('post_likes')->insert(['post_id' => $post->id, 'user_id' => $user->id, 'created_at' => now()]);
        DB::table('saved_posts')->insert(['post_id' => $post->id, 'user_id' => $user->id, 'created_at' => now()]);
        try {
            DB::table('post_likes')->insert(['post_id' => $post->id, 'user_id' => $user->id, 'created_at' => now()]);
            $this->fail('Duplicate like should fail.');
        } catch (QueryException) {
            $this->assertDatabaseCount('post_likes', 1);
        }
        $this->expectException(QueryException::class);
        DB::table('saved_posts')->insert(['post_id' => $post->id, 'user_id' => $user->id, 'created_at' => now()]);
    }

    public function test_deleting_post_cascades_media_likes_saves_and_comments(): void
    {
        [$author, $viewer] = User::factory(2)->create();
        $post = Post::factory()->create(['author_id' => $author->id]);
        DB::table('post_media')->insert(['id' => (string) Str::ulid(), 'post_id' => $post->id, 'type' => 'image', 'url' => 'https://example.test/image.jpg', 'sort_order' => 0, 'created_at' => now(), 'updated_at' => now()]);
        DB::table('post_likes')->insert(['post_id' => $post->id, 'user_id' => $viewer->id, 'created_at' => now()]);
        DB::table('saved_posts')->insert(['post_id' => $post->id, 'user_id' => $viewer->id, 'created_at' => now()]);
        $post->comments()->create(['user_id' => $viewer->id, 'content' => 'Test']);
        $post->forceDelete();
        $this->assertDatabaseMissing('post_media', ['post_id' => $post->id]);
        $this->assertDatabaseMissing('post_likes', ['post_id' => $post->id]);
        $this->assertDatabaseMissing('saved_posts', ['post_id' => $post->id]);
        $this->assertDatabaseMissing('comments', ['post_id' => $post->id]);
    }
}
