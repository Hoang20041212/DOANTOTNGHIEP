<?php

namespace Tests\Feature;

use App\Events\ConversationUpdated;
use App\Events\MessageSent;
use App\Models\PostMedia;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Tests\TestCase;

class GroupChatApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Event::fake([MessageSent::class, ConversationUpdated::class]);
    }

    public function test_owner_creates_group_with_members_and_persisted_system_message(): void
    {
        [$owner, $first, $second] = User::factory(3)->create();
        $response = $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'Lume Team',
            'member_ids' => [$first->id, $second->id],
        ])->assertCreated()
            ->assertJsonPath('data.type', 'group')
            ->assertJsonPath('data.name', 'Lume Team')
            ->assertJsonPath('data.member_count', 3)
            ->assertJsonPath('data.current_user_role', 'owner');

        $id = $response->json('data.id');
        $this->assertDatabaseHas('conversation_members', ['conversation_id' => $id, 'user_id' => $owner->id, 'role' => 'owner']);
        $this->assertDatabaseHas('messages', ['conversation_id' => $id, 'type' => 'system']);
        Event::assertDispatched(MessageSent::class);
        Event::assertDispatched(ConversationUpdated::class);
    }

    public function test_group_requires_two_other_unique_members(): void
    {
        [$owner, $member] = User::factory(2)->create();
        $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'Too small', 'member_ids' => [$member->id],
        ])->assertUnprocessable();
        $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'x', 'member_ids' => [$member->id, User::factory()->create()->id],
        ])->assertUnprocessable();
        $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'Duplicate', 'member_ids' => [$member->id, $member->id],
        ])->assertUnprocessable();
    }

    public function test_all_members_can_read_send_and_outsider_is_forbidden(): void
    {
        [$owner, $first, $second, $outsider] = User::factory(4)->create();
        $id = $this->createGroup($owner, [$first, $second]);
        $this->withToken($this->tokenFor($first))->getJson("/api/v1/conversations/{$id}")->assertOk();
        $this->withToken($this->tokenFor($second))->postJson("/api/v1/conversations/{$id}/messages", ['type' => 'text', 'content' => 'Hello group'])->assertCreated();
        $this->withToken($this->tokenFor($outsider))->getJson("/api/v1/conversations/{$id}/messages")->assertForbidden();
        $this->withToken($this->tokenFor($outsider))->postJson("/api/v1/conversations/{$id}/messages", ['type' => 'text', 'content' => 'No'])->assertForbidden();
        $this->withToken($this->tokenFor($first))->postJson("/api/v1/conversations/{$id}/members", ['user_ids' => [$outsider->id]])->assertForbidden();
        $this->withToken($this->tokenFor($first))->postJson("/api/v1/conversations/{$id}/transfer-owner", ['user_id' => $second->id])->assertForbidden();
    }

    public function test_group_limit_and_owned_avatar_media_are_validated(): void
    {
        $owner = User::factory()->create();
        $tooMany = User::factory(50)->create();
        $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'Too many', 'member_ids' => $tooMany->pluck('id')->all(),
        ])->assertUnprocessable();

        [$first, $second] = $tooMany->take(2)->values();
        $id = $this->createGroup($owner, [$first, $second]);
        $media = PostMedia::create([
            'user_id' => $owner->id, 'type' => 'image', 'provider' => 'cloudinary',
            'public_id' => 'group/avatar', 'url' => 'https://example.com/group.jpg',
            'status' => 'temporary', 'sort_order' => 0,
        ]);
        $this->withToken($this->tokenFor($owner))->patchJson("/api/v1/conversations/{$id}", ['media_id' => $media->id])
            ->assertOk()->assertJsonPath('data.avatar_url', 'https://example.com/group.jpg');
        $this->assertDatabaseHas('post_media', ['id' => $media->id, 'status' => 'attached_group']);
    }

    public function test_owner_can_rename_add_promote_demote_and_remove(): void
    {
        [$owner, $first, $second, $added] = User::factory(4)->create();
        $id = $this->createGroup($owner, [$first, $second]);
        $token = $this->tokenFor($owner);
        $this->withToken($token)->patchJson("/api/v1/conversations/{$id}", ['name' => 'Renamed'])->assertOk()->assertJsonPath('data.name', 'Renamed');
        $this->withToken($token)->postJson("/api/v1/conversations/{$id}/members", ['user_ids' => [$added->id]])->assertOk()->assertJsonPath('data.member_count', 4);
        $this->withToken($token)->postJson("/api/v1/conversations/{$id}/admins/{$first->id}")->assertOk();
        $this->assertDatabaseHas('conversation_members', ['conversation_id' => $id, 'user_id' => $first->id, 'role' => 'admin']);
        $this->withToken($token)->deleteJson("/api/v1/conversations/{$id}/admins/{$first->id}")->assertOk();
        $this->withToken($token)->deleteJson("/api/v1/conversations/{$id}/members/{$added->id}")->assertOk();
        $this->assertDatabaseMissing('conversation_members', ['conversation_id' => $id, 'user_id' => $added->id]);
    }

    public function test_admin_can_add_and_remove_member_but_cannot_manage_owner_or_admins(): void
    {
        [$owner, $admin, $member, $added] = User::factory(4)->create();
        $id = $this->createGroup($owner, [$admin, $member]);
        $this->withToken($this->tokenFor($owner))->postJson("/api/v1/conversations/{$id}/admins/{$admin->id}")->assertOk();
        $adminToken = $this->tokenFor($admin);
        $this->withToken($adminToken)->postJson("/api/v1/conversations/{$id}/members", ['user_ids' => [$added->id]])->assertOk();
        $this->withToken($adminToken)->deleteJson("/api/v1/conversations/{$id}/members/{$member->id}")->assertOk();
        $this->withToken($adminToken)->deleteJson("/api/v1/conversations/{$id}/members/{$owner->id}")->assertForbidden();
        $this->withToken($adminToken)->postJson("/api/v1/conversations/{$id}/admins/{$added->id}")->assertForbidden();
    }

    public function test_owner_transfer_and_leave_rules_are_enforced(): void
    {
        [$owner, $first, $second] = User::factory(3)->create();
        $id = $this->createGroup($owner, [$first, $second]);
        $ownerToken = $this->tokenFor($owner);
        $this->withToken($ownerToken)->postJson("/api/v1/conversations/{$id}/leave")->assertUnprocessable();
        $this->withToken($ownerToken)->postJson("/api/v1/conversations/{$id}/transfer-owner", ['user_id' => $first->id])->assertOk();
        $this->assertDatabaseHas('conversation_members', ['conversation_id' => $id, 'user_id' => $first->id, 'role' => 'owner']);
        $this->assertDatabaseHas('conversation_members', ['conversation_id' => $id, 'user_id' => $owner->id, 'role' => 'admin']);
        $this->withToken($ownerToken)->postJson("/api/v1/conversations/{$id}/leave")->assertOk();
        $this->withToken($ownerToken)->getJson("/api/v1/conversations/{$id}")->assertForbidden();
    }

    public function test_removed_member_loses_history_and_private_channel_access(): void
    {
        [$owner, $first, $second] = User::factory(3)->create();
        $id = $this->createGroup($owner, [$first, $second]);
        $this->withToken($this->tokenFor($owner))->deleteJson("/api/v1/conversations/{$id}/members/{$second->id}")->assertOk();
        $token = $this->tokenFor($second);
        $this->withToken($token)->getJson("/api/v1/conversations/{$id}/messages")->assertForbidden();
        $this->withToken($token)->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '2.1', 'channel_name' => "private-conversation.{$id}",
        ])->assertForbidden();
    }

    private function createGroup(User $owner, array $members): string
    {
        return $this->withToken($this->tokenFor($owner))->postJson('/api/v1/conversations/groups', [
            'name' => 'Test group',
            'member_ids' => collect($members)->pluck('id')->all(),
        ])->assertCreated()->json('data.id');
    }
}
