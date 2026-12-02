<?php

namespace App\Services;

use App\Models\RefreshToken;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class TokenService
{
    /** @return array{access_token:string,refresh_token:string,token_type:string,expires_in:int} */
    public function issue(User $user, Request $request, ?string $familyId = null, ?RefreshToken $previous = null): array
    {
        $accessToken = Str::random(80);
        $refreshToken = Str::random(96);
        $accessTtl = (int) config('auth.access_token_ttl', 900);
        $refreshTtl = (int) config('auth.refresh_token_ttl', 2592000);
        RefreshToken::create([
            'session_created_at' => $previous?->session_created_at ?? $previous?->created_at ?? now(),
            'last_active_at' => now(),
            'device_name' => $previous?->device_name ?? Str::limit((string) $request->header('X-Device-Name', $request->userAgent() ?: 'Unknown device'), 120, ''),
            'user_id' => $user->id, 'family_id' => $familyId ?? (string) Str::ulid(),
            'access_token_hash' => hash('sha256', $accessToken), 'refresh_token_hash' => hash('sha256', $refreshToken),
            'access_expires_at' => now()->addSeconds($accessTtl), 'expires_at' => now()->addSeconds($refreshTtl),
            'user_agent' => Str::limit((string) $request->userAgent(), 500, ''), 'ip_address' => $request->ip(),
        ]);

        return ['access_token' => $accessToken, 'refresh_token' => $refreshToken, 'token_type' => 'Bearer', 'expires_in' => $accessTtl];
    }

    /** @return array{access_token:string,refresh_token:string,token_type:string,expires_in:int}|null */
    public function rotate(string $plainToken, Request $request): ?array
    {
        return DB::transaction(function () use ($plainToken, $request): ?array {
            $token = RefreshToken::query()->where('refresh_token_hash', hash('sha256', $plainToken))->lockForUpdate()->first();
            if (! $token || $token->expires_at->isPast()) {
                return null;
            }
            if ($token->revoked_at) {
                RefreshToken::query()->where('family_id', $token->family_id)->whereNull('revoked_at')->update(['revoked_at' => now()]);

                return null;
            }
            if (! $token->user || $token->user->isSuspended() || $token->user->account_status !== 'active') {
                $this->revoke($token);
                return null;
            }
            $token->update(['revoked_at' => now()]);
            $result = $this->issue($token->user, $request, $token->family_id, $token);
            $replacement = RefreshToken::query()->where('access_token_hash', hash('sha256', $result['access_token']))->firstOrFail();
            $token->update(['replaced_by_token_id' => $replacement->id]);

            return $result;
        });
    }

    public function revoke(?RefreshToken $token): void
    {
        if ($token) {
            RefreshToken::where('user_id', $token->user_id)->where('family_id', $token->family_id)->whereNull('revoked_at')->update(['revoked_at' => now()]);
        }
    }
}
