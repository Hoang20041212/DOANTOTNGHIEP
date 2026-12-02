<?php

namespace App\Http\Middleware;

use App\Models\RefreshToken;
use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

class AuthenticateAccessToken
{
    public function handle(Request $request, Closure $next): Response
    {
        $plainToken = $request->bearerToken();

        if (! $plainToken) {
            return ApiResponse::error('Vui lòng đăng nhập', 'UNAUTHENTICATED', 401);
        }

        $session = RefreshToken::query()
            ->with('user')
            ->where('access_token_hash', hash('sha256', $plainToken))
            ->whereNull('revoked_at')
            ->where('access_expires_at', '>', now())
            ->first();

        if (! $session || ! $session->user || $session->user->trashed()) {
            return ApiResponse::error('Phiên đăng nhập không hợp lệ hoặc đã hết hạn', 'UNAUTHENTICATED', 401);
        }

        if ($session->user->isSuspended()) {
            return ApiResponse::error('Account suspended', 'ACCOUNT_SUSPENDED', 403);
        }
        if ($session->user->account_status !== 'active') {
            return ApiResponse::error('Account inactive', 'UNAUTHENTICATED', 401);
        }
        if (! $session->last_active_at || $session->last_active_at->lt(now()->subMinute())) {
            $session->forceFill(['last_active_at' => now()])->saveQuietly();
        }

        Auth::setUser($session->user);
        $request->setUserResolver(fn () => $session->user);
        $request->attributes->set('access_session', $session);

        if (! $session->user->last_active_at || $session->user->last_active_at->lt(now()->subMinutes(5))) {
            $session->user->forceFill(['last_active_at' => now()])->saveQuietly();
        }

        return $next($request);
    }
}
