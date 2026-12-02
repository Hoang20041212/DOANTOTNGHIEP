<?php

namespace Tests\Feature;

use App\Models\Post;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class PostApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_create_show_update_and_soft_delete_post(): void
    {
        $user = User::factory()->create();
        $token = $this->tokenFor($user);
        $created = $this->withToken($token)->postJson('/api/v1/posts', ['content' => 'Bài viết đầu tiên', 'visibility' => 'public', 'media_ids' => []])->assertCreated()->assertJsonPath('data.author.id', $user->id);
        $id = $created->json('data.id');
        $this->withToken($token)->getJson("/api/v1/posts/{$id}")->assertOk()->assertJsonPath('data.content', 'Bài viết đầu tiên');
        $this->withToken($token)->patchJson("/api/v1/posts/{$id}", ['content' => 'Đã sửa'])->assertOk()->assertJsonPath('data.content', 'Đã sửa');
        $this->withToken($token)->deleteJson("/api/v1/posts/{$id}")->assertNoContent();
        $this->assertSoftDeleted('posts', ['id' => $id]);
    }

    public function test_other_user_cannot_modify_post(): void
    {
        $post = Post::factory()->create();
        $other = User::factory()->create();
        $token = $this->tokenFor($other);
        $this->withToken($token)->patchJson("/api/v1/posts/{$post->id}", ['content' => 'No'])->assertForbidden()->assertJsonPath('code', 'FORBIDDEN');
        $this->withToken($token)->deleteJson("/api/v1/posts/{$post->id}")->assertForbidden();
    }

    public function test_feed_contains_public_own_and_followed_posts_but_not_private_others(): void
    {
        [$viewer, $followed, $stranger] = User::factory(3)->create();
        $viewer->following()->attach($followed->id, ['created_at' => now()]);
        $public = Post::factory()->create(['author_id' => $stranger->id, 'visibility' => 'public']);
        $followers = Post::factory()->create(['author_id' => $followed->id, 'visibility' => 'followers']);
        $private = Post::factory()->create(['author_id' => $stranger->id, 'visibility' => 'private']);
        $own = Post::factory()->create(['author_id' => $viewer->id, 'visibility' => 'private']);
        $ids = collect($this->withToken($this->tokenFor($viewer))->getJson('/api/v1/feed')->assertOk()->json('data'))->pluck('id');
        $this->assertTrue($ids->contains($public->id));
        $this->assertTrue($ids->contains($followers->id));
        $this->assertTrue($ids->contains($own->id));
        $this->assertFalse($ids->contains($private->id));
    }

    public function test_user_posts_apply_viewer_visibility_and_profile_count(): void
    {
        [$author, $follower, $stranger] = User::factory(3)->create();
        $follower->following()->attach($author->id, ['created_at' => now()]);
        $public = Post::factory()->create(['author_id' => $author->id, 'visibility' => 'public']);
        $followers = Post::factory()->create(['author_id' => $author->id, 'visibility' => 'followers']);
        $private = Post::factory()->create(['author_id' => $author->id, 'visibility' => 'private']);

        $ownIds = collect($this->withToken($this->tokenFor($author))->getJson("/api/v1/users/{$author->id}/posts")->assertOk()->json('data'))->pluck('id');
        $followerIds = collect($this->withToken($this->tokenFor($follower))->getJson("/api/v1/users/{$author->id}/posts")->assertOk()->json('data'))->pluck('id');
        $strangerIds = collect($this->withToken($this->tokenFor($stranger))->getJson("/api/v1/users/{$author->id}/posts")->assertOk()->json('data'))->pluck('id');

        $this->assertEqualsCanonicalizing([$public->id, $followers->id, $private->id], $ownIds->all());
        $this->assertEqualsCanonicalizing([$public->id, $followers->id], $followerIds->all());
        $this->assertSame([$public->id], $strangerIds->all());
        $this->withToken($this->tokenFor($stranger))->getJson("/api/v1/users/{$author->id}")
            ->assertOk()->assertJsonPath('data.post_count', 1);
    }

    public function test_user_posts_are_empty_for_user_without_posts_and_exclude_soft_deleted_posts(): void
    {
        $author = User::factory()->create();
        $post = Post::factory()->create(['author_id' => $author->id, 'visibility' => 'public']);
        $post->delete();

        $this->withToken($this->tokenFor($author))->getJson("/api/v1/users/{$author->id}/posts")
            ->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_user_posts_use_post_resource_and_cursor_pagination(): void
    {
        $author = User::factory()->create();
        Post::factory(3)->create(['author_id' => $author->id, 'visibility' => 'public']);
        $token = $this->tokenFor($author);
        $first = $this->withToken($token)->getJson("/api/v1/users/{$author->id}/posts?limit=2")
            ->assertOk()->assertJsonCount(2, 'data')
            ->assertJsonStructure(['data' => [['id', 'author', 'media', 'like_count', 'comment_count', 'is_liked', 'is_saved']], 'meta' => ['next_cursor', 'has_more']])
            ->assertJsonPath('meta.has_more', true);

        $cursor = urlencode($first->json('meta.next_cursor'));
        $second = $this->withToken($token)->getJson("/api/v1/users/{$author->id}/posts?limit=2&cursor={$cursor}")
            ->assertOk()->assertJsonCount(1, 'data');
        $this->assertEmpty(array_intersect(
            collect($first->json('data'))->pluck('id')->all(),
            collect($second->json('data'))->pluck('id')->all(),
        ));
    }

    public function test_private_post_visibility_is_enforced(): void
    {
        $post = Post::factory()->create(['visibility' => 'private']);
        $other = User::factory()->create();
        $this->withToken($this->tokenFor($other))->getJson("/api/v1/posts/{$post->id}")->assertForbidden();
    }

    public function test_like_and_save_are_idempotent_and_removable(): void
    {
        $post = Post::factory()->create(['visibility' => 'public']);
        $user = User::factory()->create();
        $token = $this->tokenFor($user);
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/like")->assertCreated()->assertJsonPath('data.like_count', 1);
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/like")->assertCreated()->assertJsonPath('data.like_count', 1);
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/save")->assertCreated();
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/save")->assertCreated();
        $this->assertDatabaseCount('post_likes', 1);
        $this->assertDatabaseCount('saved_posts', 1);
        $this->withToken($token)->deleteJson("/api/v1/posts/{$post->id}/like")->assertNoContent();
        $this->withToken($token)->deleteJson("/api/v1/posts/{$post->id}/save")->assertNoContent();
    }

    public function test_unlike_unsave_and_hide_require_current_view_permission(): void
    {
        [$viewer, $privateAuthor, $blockedAuthor, $removedAuthor, $publicAuthor] = User::factory(5)->create();
        $private = Post::factory()->create(['author_id' => $privateAuthor->id, 'visibility' => 'private']);
        $blocked = Post::factory()->create(['author_id' => $blockedAuthor->id, 'visibility' => 'public']);
        $removed = Post::factory()->create(['author_id' => $removedAuthor->id, 'visibility' => 'public', 'removed_at' => now()]);
        $public = Post::factory()->create(['author_id' => $publicAuthor->id, 'visibility' => 'public']);
        DB::table('blocked_users')->insert(['blocker_id' => $blockedAuthor->id, 'blocked_id' => $viewer->id, 'created_at' => now()]);

        foreach ([$private, $blocked, $removed] as $post) {
            $post->likedBy()->attach($viewer->id, ['created_at' => now()]);
            $post->savedBy()->attach($viewer->id, ['created_at' => now()]);
        }
        $token = $this->tokenFor($viewer);
        foreach ([$private, $blocked, $removed] as $post) {
            $this->withToken($token)->deleteJson("/api/v1/posts/{$post->id}/like")->assertForbidden();
            $this->withToken($token)->deleteJson("/api/v1/posts/{$post->id}/save")->assertForbidden();
            $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/hide")->assertForbidden();
            $this->assertDatabaseHas('post_likes', ['post_id' => $post->id, 'user_id' => $viewer->id]);
            $this->assertDatabaseHas('saved_posts', ['post_id' => $post->id, 'user_id' => $viewer->id]);
            $this->assertDatabaseMissing('hidden_posts', ['post_id' => $post->id, 'user_id' => $viewer->id]);
        }

        $public->likedBy()->attach($viewer->id, ['created_at' => now()]);
        $public->savedBy()->attach($viewer->id, ['created_at' => now()]);
        $this->withToken($token)->deleteJson("/api/v1/posts/{$public->id}/like")->assertNoContent();
        $this->withToken($token)->deleteJson("/api/v1/posts/{$public->id}/save")->assertNoContent();
        $this->withToken($token)->postJson("/api/v1/posts/{$public->id}/hide")->assertOk();
        $this->assertDatabaseHas('hidden_posts', ['post_id' => $public->id, 'user_id' => $viewer->id]);
    }

    public function test_comments_support_one_reply_level_and_cursor_list(): void
    {
        $post = Post::factory()->create(['visibility' => 'public']);
        $user = User::factory()->create();
        $token = $this->tokenFor($user);
        $parent = $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/comments", ['content' => 'Bình luận'])->assertCreated();
        $reply = $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/comments", ['content' => 'Trả lời', 'parent_comment_id' => $parent->json('data.id')])->assertCreated();
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/comments", ['content' => 'Quá sâu', 'parent_comment_id' => $reply->json('data.id')])->assertUnprocessable();
        $this->withToken($token)->getJson("/api/v1/posts/{$post->id}/comments")->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_post_requires_content_or_media_and_valid_visibility(): void
    {
        $user = User::factory()->create();
        $this->withToken($this->tokenFor($user))->postJson('/api/v1/posts', ['visibility' => 'unknown', 'media_ids' => []])->assertUnprocessable()->assertJsonPath('code', 'VALIDATION_ERROR');
    }

    public function test_missing_post_uses_not_found_error_envelope(): void
    {
        $user = User::factory()->create();
        $this->withToken($this->tokenFor($user))->getJson('/api/v1/posts/01ARZ3NDEKTSV4RRFFQ69G5FAV')->assertNotFound()->assertJsonPath('success', false)->assertJsonPath('code', 'NOT_FOUND');
    }
}
