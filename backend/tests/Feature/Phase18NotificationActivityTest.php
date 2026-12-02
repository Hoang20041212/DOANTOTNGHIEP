<?php

namespace Tests\Feature;

use App\Events\NotificationCreated;
use App\Models\Comment;
use App\Models\Notification;
use App\Models\Post;
use App\Models\User;
use App\Services\NotificationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Str;
use Tests\TestCase;

class Phase18NotificationActivityTest extends TestCase
{
    use RefreshDatabase;

    public function test_filters_mark_unread_and_ownership_keep_count_correct(): void
    {
        $user = User::factory()->create();
        $other = User::factory()->create();
        $social = Notification::create(['user_id' => $user->id, 'type' => 'post_like', 'category' => 'social_interactions', 'title' => 'Like', 'body' => 'body']);
        Notification::create(['user_id' => $user->id, 'type' => 'message', 'category' => 'messages', 'title' => 'Message', 'body' => 'body']);
        $foreign = Notification::create(['user_id' => $other->id, 'type' => 'system', 'category' => 'mandatory_system', 'title' => 'Private', 'body' => 'body']);
        $token = $this->tokenFor($user);

        $this->withToken($token)->getJson('/api/v1/notifications?filter=unread&category=social_interactions')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('meta.unread_count', 2);
        $this->withToken($token)->patchJson("/api/v1/notifications/{$social->id}/read")->assertOk()->assertJsonPath('meta.unread_count', 1);
        $this->withToken($token)->patchJson("/api/v1/notifications/{$social->id}/unread")->assertOk()->assertJsonPath('meta.unread_count', 2);
        $this->withToken($token)->patchJson("/api/v1/notifications/{$foreign->id}/unread")->assertNotFound();
        $this->withToken($token)->postJson('/api/v1/notifications/read-all')->assertOk()->assertJsonPath('data.unread_count', 0);
        $this->assertDatabaseHas('notifications', ['id' => $foreign->id, 'is_read' => false]);
    }

    public function test_preferences_are_server_enforced_but_mandatory_events_cannot_be_disabled(): void
    {
        Queue::fake();
        $actor = User::factory()->create();
        $recipient = User::factory()->create();
        $token = $this->tokenFor($recipient);

        $this->withToken($token)->getJson('/api/v1/notification-preferences')->assertOk()->assertJsonPath('data.mandatory_system', true);
        $this->withToken($token)->patchJson('/api/v1/notification-preferences', ['social_interactions' => false, 'push_enabled' => false])->assertOk()->assertJsonPath('data.social_interactions', false);

        $service = app(NotificationService::class);
        $this->assertNull($service->create($recipient, $actor, 'post_like', 'post', (string) Str::ulid(), 'Like', 'Like body'));
        $this->assertNotNull($service->create($recipient, null, 'account_suspended', 'moderation_status', $recipient->id, 'Suspended', 'Reason'));
        $this->assertDatabaseCount('notifications', 1);
        Queue::assertNothingPushed();
    }

    public function test_blocked_relationship_suppresses_new_social_notification(): void
    {
        $actor = User::factory()->create();
        $recipient = User::factory()->create();
        DB::table('blocked_users')->insert(['blocker_id' => $recipient->id, 'blocked_id' => $actor->id, 'created_at' => now()]);

        $notification = app(NotificationService::class)->create($recipient, $actor, 'follow', 'user', $actor->id, 'Follow', 'body');

        $this->assertNull($notification);
        $this->assertDatabaseCount('notifications', 0);
    }

    public function test_realtime_dispatch_and_dedupe_use_notification_id_record(): void
    {
        Event::fake([NotificationCreated::class]);
        Queue::fake();
        $actor = User::factory()->create();
        $recipient = User::factory()->create();
        $service = app(NotificationService::class);

        $first = $service->create($recipient, $actor, 'post_like', 'post', '01ARZ3NDEKTSV4RRFFQ69G5FAV', 'Like', 'body', dedupe: true);
        $second = $service->create($recipient, $actor, 'post_like', 'post', '01ARZ3NDEKTSV4RRFFQ69G5FAV', 'Like', 'body', dedupe: true);

        $this->assertSame($first->id, $second->id);
        $this->assertDatabaseCount('notifications', 1);
        Event::assertDispatched(NotificationCreated::class, 2);
    }

    public function test_activity_reuses_real_likes_saves_and_comments_for_current_user_only(): void
    {
        $user = User::factory()->create();
        $other = User::factory()->create();
        $post = Post::factory()->create();
        $post->likedBy()->attach($user->id, ['created_at' => now()]);
        $post->savedBy()->attach($user->id, ['created_at' => now()]);
        Comment::factory()->create(['post_id' => $post->id, 'user_id' => $user->id, 'content' => 'My activity']);

        $token = $this->tokenFor($user);
        $this->withToken($token)->getJson('/api/v1/activity/liked-posts')->assertOk()->assertJsonPath('data.0.post.id', $post->id);
        $this->withToken($token)->getJson('/api/v1/activity/saved-posts')->assertOk()->assertJsonPath('data.0.post.id', $post->id);
        $this->withToken($token)->getJson('/api/v1/activity/comments')->assertOk()->assertJsonPath('data.0.preview', 'My activity');
        $this->withToken($this->tokenFor($other))->getJson('/api/v1/activity/comments')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_device_token_cannot_be_deleted_by_another_user(): void
    {
        $owner = User::factory()->create();
        $other = User::factory()->create();
        $device = $owner->deviceTokens()->create(['token' => 'private-token', 'token_hash' => hash('sha256', 'private-token'), 'platform' => 'android']);

        $this->withToken($this->tokenFor($other))->deleteJson("/api/v1/devices/{$device->id}")->assertNoContent();
        $this->assertDatabaseHas('device_tokens', ['id' => $device->id, 'user_id' => $owner->id]);
    }
}
