<?php

namespace Tests\Feature;

use App\Contracts\PushGateway;
use App\Events\NotificationCreated;
use App\Jobs\SendNotificationPush;
use App\Models\Conversation;
use App\Models\Notification;
use App\Models\Order;
use App\Models\Post;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

class NotificationApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['services.fcm.enabled' => true]);
        Event::fake([NotificationCreated::class]);
    }

    private function auth(User $user): array
    {
        $response = $this->postJson('/api/v1/auth/login', ['login' => $user->email, 'password' => 'password']);

        return ['Authorization' => 'Bearer '.$response->json('data.access_token')];
    }

    public function test_follow_like_comment_and_self_actions_create_expected_notifications(): void
    {
        Queue::fake();
        $actor = User::factory()->create(['password' => 'password']);
        $owner = User::factory()->create(['password' => 'password']);
        $headers = $this->auth($actor);
        $this->postJson("/api/v1/users/{$owner->id}/follow", [], $headers)->assertCreated();
        $post = Post::create(['author_id' => $owner->id, 'content' => 'hello', 'visibility' => 'public']);
        $this->postJson("/api/v1/posts/{$post->id}/like", [], $headers)->assertCreated();
        $this->postJson("/api/v1/posts/{$post->id}/comments", ['content' => 'nice'], $headers)->assertCreated();
        $this->assertDatabaseCount('notifications', 3);
        $this->assertSame(['follow', 'post_comment', 'post_like'], Notification::pluck('type')->sort()->values()->all());
        Queue::assertPushed(SendNotificationPush::class, 3);

        $selfPost = Post::create(['author_id' => $actor->id, 'content' => 'self', 'visibility' => 'public']);
        $this->postJson("/api/v1/posts/{$selfPost->id}/like", [], $headers)->assertCreated();
        $this->assertDatabaseCount('notifications', 3);
    }

    public function test_list_cursor_read_read_all_and_ownership(): void
    {
        $user = User::factory()->create(['password' => 'password']);
        $other = User::factory()->create(['password' => 'password']);
        $items = collect(range(1, 3))->map(fn ($i) => Notification::create(['user_id' => $user->id, 'type' => 'system', 'title' => "N{$i}", 'body' => 'body']));
        $foreign = Notification::create(['user_id' => $other->id, 'type' => 'system', 'title' => 'private', 'body' => 'body']);
        $headers = $this->auth($user);
        $page = $this->getJson('/api/v1/notifications?limit=2', $headers)->assertOk()->assertJsonPath('meta.has_more', true)->assertJsonPath('meta.unread_count', 3);
        $this->getJson('/api/v1/notifications?limit=2&cursor='.$page->json('meta.next_cursor'), $headers)->assertOk();
        $this->patchJson("/api/v1/notifications/{$items[0]->id}/read", [], $headers)->assertOk()->assertJsonPath('meta.unread_count', 2);
        $this->patchJson("/api/v1/notifications/{$foreign->id}/read", [], $headers)->assertNotFound();
        $this->postJson('/api/v1/notifications/read-all', [], $headers)->assertOk()->assertJsonPath('data.unread_count', 0);
    }

    public function test_device_registration_is_unique_and_scoped(): void
    {
        $user = User::factory()->create(['password' => 'password']);
        $headers = $this->auth($user);
        $created = $this->postJson('/api/v1/devices', ['token' => 'token-123', 'platform' => 'android', 'device_name' => 'Pixel'], $headers)->assertCreated();
        $this->postJson('/api/v1/devices', ['token' => 'token-123', 'platform' => 'android'], $headers)->assertOk();
        $this->assertDatabaseCount('device_tokens', 1);
        $this->deleteJson('/api/v1/devices/'.$created->json('data.id'), [], $headers)->assertNoContent();
        $this->assertDatabaseCount('device_tokens', 0);
    }

    public function test_invalid_push_token_is_cleaned_up(): void
    {
        $user = User::factory()->create();
        $device = $user->deviceTokens()->create(['token' => 'dead', 'token_hash' => hash('sha256', 'dead'), 'platform' => 'android']);
        $notification = Notification::create(['user_id' => $user->id, 'type' => 'system', 'title' => 'T', 'body' => 'B']);
        $this->app->instance(PushGateway::class, new class implements PushGateway
        {
            public function send(array $tokens, string $title, string $body, array $data): array
            {
                return ['invalid' => $tokens];
            }
        });
        (new SendNotificationPush($notification->id))->handle($this->app->make(PushGateway::class));
        $this->assertDatabaseMissing('device_tokens', ['id' => $device->id]);
    }

    public function test_push_failure_does_not_fail_social_action(): void
    {
        $actor = User::factory()->create(['password' => 'password']);
        $owner = User::factory()->create();
        $owner->deviceTokens()->create(['token' => 'live', 'token_hash' => hash('sha256', 'live'), 'platform' => 'android']);
        $this->app->instance(PushGateway::class, new class implements PushGateway
        {
            public function send(array $tokens, string $title, string $body, array $data): array
            {
                throw new \RuntimeException('Firebase unavailable');
            }
        });

        $this->postJson("/api/v1/users/{$owner->id}/follow", [], $this->auth($actor))->assertCreated();
        $this->assertDatabaseHas('follows', ['follower_id' => $actor->id, 'following_id' => $owner->id]);
        $this->assertDatabaseHas('notifications', ['user_id' => $owner->id, 'type' => 'follow']);
    }

    public function test_every_fulfilment_status_change_creates_order_notification(): void
    {
        Queue::fake();
        $user = User::factory()->create();
        $order = Order::create([
            'user_id' => $user->id, 'order_code' => 'LUME-STATUS1', 'status' => 'pending',
            'subtotal' => 1000, 'shipping_fee' => 0, 'discount_amount' => 0, 'total_amount' => 1000,
            'shipping_address_snapshot' => [], 'shipping_method' => 'standard', 'payment_method' => 'cod', 'payment_status' => 'pending',
        ]);
        foreach (['confirmed', 'processing', 'shipping', 'delivered', 'cancelled'] as $status) {
            $order->update(['status' => $status]);
        }
        $this->assertDatabaseCount('notifications', 5);
        $this->assertSame(['cancelled', 'confirmed', 'delivered', 'processing', 'shipping'], Notification::pluck('data')->map(fn ($data) => $data['status'])->sort()->values()->all());
    }

    public function test_direct_and_group_messages_notify_every_recipient_except_sender(): void
    {
        Queue::fake();
        [$sender, $first, $second] = User::factory(3)->create(['password' => 'password']);
        $direct = Conversation::create(['type' => 'direct', 'direct_key' => Conversation::directKey($sender->id, $first->id)]);
        $direct->members()->attach([$sender->id => ['joined_at' => now()], $first->id => ['joined_at' => now()]]);
        $this->postJson("/api/v1/conversations/{$direct->id}/messages", ['type' => 'text', 'content' => 'Xin chào'], $this->auth($sender))->assertCreated();
        $this->assertDatabaseHas('notifications', ['user_id' => $first->id, 'actor_id' => $sender->id, 'type' => 'message', 'reference_id' => $direct->id]);

        $group = Conversation::create(['type' => 'group', 'name' => 'Team Lume', 'created_by' => $sender->id]);
        $group->members()->attach([
            $sender->id => ['role' => 'owner', 'joined_at' => now()],
            $first->id => ['role' => 'member', 'joined_at' => now()],
            $second->id => ['role' => 'member', 'joined_at' => now()],
        ]);
        $this->postJson("/api/v1/conversations/{$group->id}/messages", ['type' => 'text', 'content' => 'Mai họp nhé'], $this->auth($sender))->assertCreated();
        $this->assertSame(2, Notification::where('type', 'group_message')->where('reference_id', $group->id)->count());
        $this->assertFalse(Notification::where('user_id', $sender->id)->exists());
    }
}
