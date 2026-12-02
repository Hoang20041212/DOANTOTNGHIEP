<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class ProfileFollowApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_blocked_users_cannot_bypass_profile_detail_or_user_search_in_either_direction(): void
    {
        [$first, $second] = User::factory(2)->create();
        $second->update(['username' => 'e2e_block_target']);
        $token = $this->tokenFor($first);

        foreach ([[$first->id, $second->id], [$second->id, $first->id]] as [$blocker, $blocked]) {
            DB::table('blocked_users')->insert(['blocker_id' => $blocker, 'blocked_id' => $blocked, 'created_at' => now()]);
            $this->withToken($token)->getJson("/api/v1/users/{$second->id}")->assertNotFound();
            $this->withToken($token)->getJson('/api/v1/users?q=e2e_block_target')->assertOk()->assertJsonCount(0, 'data');
            DB::table('blocked_users')->delete();
        }
    }

    public function test_profile_can_be_read_and_own_profile_updated(): void
    {
        $viewer = User::factory()->create();
        $profile = User::factory()->create();
        $this->withToken($this->tokenFor($viewer))->getJson("/api/v1/users/{$profile->id}")->assertOk()->assertJsonPath('data.username', $profile->username)->assertJsonPath('data.is_following', false);
        $this->withToken($this->tokenFor($viewer))->patchJson('/api/v1/me', ['display_name' => 'Tên mới', 'bio' => 'Lume bio'])->assertOk()->assertJsonPath('data.display_name', 'Tên mới');
    }

    public function test_profile_can_be_read_by_username(): void
    {
        $viewer = User::factory()->create();
        $profile = User::factory()->create(['username' => 'huyframes']);

        $this->withToken($this->tokenFor($viewer))
            ->getJson('/api/v1/users/huyframes')
            ->assertOk()
            ->assertJsonPath('data.id', $profile->id)
            ->assertJsonPath('data.username', 'huyframes');
    }

    public function test_follow_is_idempotent_and_unfollow_works(): void
    {
        [$viewer, $target] = User::factory(2)->create();
        $token = $this->tokenFor($viewer);
        $this->withToken($token)->postJson("/api/v1/users/{$target->id}/follow")->assertCreated()->assertJsonPath('data.is_following', true);
        $this->withToken($token)->postJson("/api/v1/users/{$target->id}/follow")->assertCreated();
        $this->assertDatabaseCount('follows', 1);
        $this->withToken($token)->getJson("/api/v1/users/{$target->id}")->assertJsonPath('data.is_following', true)->assertJsonPath('data.follower_count', 1);
        $this->withToken($token)->deleteJson("/api/v1/users/{$target->id}/follow")->assertNoContent();
        $this->assertDatabaseCount('follows', 0);
    }

    public function test_user_cannot_follow_self(): void
    {
        $user = User::factory()->create();
        $this->withToken($this->tokenFor($user))->postJson("/api/v1/users/{$user->id}/follow")->assertUnprocessable()->assertJsonPath('code', 'VALIDATION_ERROR');
    }

    public function test_follow_lists_are_cursor_paginated(): void
    {
        $target = User::factory()->create();
        $followers = User::factory(3)->create();
        foreach ($followers as $follower) {
            $follower->following()->attach($target->id, ['created_at' => now()]);
        }
        $response = $this->withToken($this->tokenFor($target))->getJson("/api/v1/users/{$target->id}/followers?limit=2");
        $response->assertOk()->assertJsonCount(2, 'data')->assertJsonStructure(['meta' => ['next_cursor', 'has_more']]);
    }

    public function test_protected_routes_require_access_token(): void
    {
        $user = User::factory()->create();
        $this->getJson("/api/v1/users/{$user->id}")->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
    }
}
