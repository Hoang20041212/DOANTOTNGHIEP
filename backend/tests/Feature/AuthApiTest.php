<?php

namespace Tests\Feature;

use App\Models\RefreshToken;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AuthApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_register_returns_contract_and_hashed_tokens(): void
    {
        $response = $this->postJson('/api/v1/auth/register', ['display_name' => 'Lume User', 'username' => 'lume.user', 'email' => 'user@lume.vn', 'password' => 'Strong123!', 'password_confirmation' => 'Strong123!']);
        $response->assertCreated()->assertJsonPath('success', true)->assertJsonStructure(['data' => ['user' => ['id', 'username', 'email'], 'access_token', 'refresh_token', 'token_type', 'expires_in'], 'message']);
        $this->assertDatabaseHas('users', ['email' => 'user@lume.vn']);
        $session = RefreshToken::firstOrFail();
        $this->assertNotSame($response->json('data.access_token'), $session->access_token_hash);
        $this->assertSame(hash('sha256', $response->json('data.refresh_token')), $session->refresh_token_hash);
    }

    public function test_register_validation_uses_error_envelope(): void
    {
        $this->postJson('/api/v1/auth/register', [])->assertUnprocessable()->assertJsonPath('success', false)->assertJsonPath('code', 'VALIDATION_ERROR')->assertJsonStructure(['errors' => ['email', 'username', 'password']]);
    }

    public function test_register_rejects_duplicate_email_and_username(): void
    {
        $existing = User::factory()->create(['username' => 'existing', 'email' => 'existing@lume.vn']);
        $payload = ['display_name' => 'Duplicate', 'username' => $existing->username, 'email' => $existing->email, 'password' => 'Strong123!', 'password_confirmation' => 'Strong123!'];
        $this->postJson('/api/v1/auth/register', $payload)->assertUnprocessable()->assertJsonStructure(['errors' => ['username', 'email']]);
    }

    public function test_login_accepts_identifier_alias_and_rejects_wrong_password(): void
    {
        $user = User::factory()->create(['username' => 'hoang', 'email' => 'hoang@lume.vn', 'password' => 'Lume123!']);
        $this->postJson('/api/v1/auth/login', ['identifier' => $user->username, 'password' => 'Lume123!'])->assertOk()->assertJsonPath('data.user.id', $user->id);
        $this->postJson('/api/v1/auth/login', ['login' => $user->email, 'password' => 'wrong'])->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
    }

    public function test_refresh_rotates_tokens_and_reuse_revokes_family(): void
    {
        $user = User::factory()->create();
        $login = $this->postJson('/api/v1/auth/login', ['login' => $user->email, 'password' => 'password'])->assertOk();
        $oldAccess = $login->json('data.access_token');
        $oldRefresh = $login->json('data.refresh_token');
        $rotated = $this->postJson('/api/v1/auth/refresh', ['refresh_token' => $oldRefresh])->assertOk();
        $this->withToken($oldAccess)->getJson('/api/v1/auth/me')->assertUnauthorized();
        $this->withToken($rotated->json('data.access_token'))->getJson('/api/v1/auth/me')->assertOk();
        $this->postJson('/api/v1/auth/refresh', ['refresh_token' => $oldRefresh])->assertUnauthorized();
        $this->withToken($rotated->json('data.access_token'))->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_logout_revokes_current_access_session(): void
    {
        $user = User::factory()->create();
        $token = $this->tokenFor($user);
        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertNoContent();
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_me_returns_authenticated_user_without_password(): void
    {
        $user = User::factory()->create();
        $response = $this->withToken($this->tokenFor($user))->getJson('/api/v1/auth/me')->assertOk()->assertJsonPath('data.id', $user->id);
        $this->assertArrayNotHasKey('password', $response->json('data'));
    }

    public function test_reset_password_token_is_one_time_and_revokes_sessions(): void
    {
        $user = User::factory()->create(['email' => 'reset@lume.vn']);
        $access = $this->tokenFor($user);
        $forgot = $this->postJson('/api/v1/auth/forgot-password', ['email' => $user->email])->assertOk();
        $payload = ['email' => $user->email, 'token' => $forgot->json('data.reset_token'), 'password' => 'NewLume123!', 'password_confirmation' => 'NewLume123!'];
        $this->postJson('/api/v1/auth/reset-password', $payload)->assertNoContent();
        $this->assertTrue(Hash::check('NewLume123!', $user->fresh()->password));
        $this->withToken($access)->getJson('/api/v1/auth/me')->assertUnauthorized();
        $this->postJson('/api/v1/auth/reset-password', $payload)->assertUnprocessable();
    }

    public function test_auth_rate_limit_uses_standard_error_envelope(): void
    {
        for ($attempt = 0; $attempt < 10; $attempt++) {
            $this->postJson('/api/v1/auth/login', ['login' => 'missing@lume.vn', 'password' => 'wrong']);
        }

        $this->postJson('/api/v1/auth/login', ['login' => 'missing@lume.vn', 'password' => 'wrong'])
            ->assertTooManyRequests()->assertJsonPath('success', false)->assertJsonPath('code', 'RATE_LIMITED');
    }
}
