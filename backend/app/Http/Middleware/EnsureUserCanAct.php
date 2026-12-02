<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureUserCanAct
{
    public function handle(Request $request, Closure $next, string $ability): Response
    {
        $user = $request->user();
        if ($user->isSuspended()) {
            return ApiResponse::error('Tài khoản của bạn đang bị hạn chế.', 'ACCOUNT_SUSPENDED', 403, [
                'reason' => $user->suspension_reason,
                'expires_at' => $user->suspended_until?->toISOString(),
            ]);
        }
        if ($user->hasActiveRestriction($ability)) {
            return ApiResponse::error('Tài khoản đang bị hạn chế thao tác này.', 'ACTION_RESTRICTED', 403);
        }

        return $next($request);
    }
}
