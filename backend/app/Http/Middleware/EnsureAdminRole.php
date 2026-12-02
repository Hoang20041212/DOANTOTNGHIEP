<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureAdminRole
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        $roles = $roles ?: ['admin', 'moderator'];
        abort_unless($request->user() && ! $request->user()->isSuspended() && $request->user()->account_status === 'active' && ! $request->user()->trashed() && in_array($request->user()->role, $roles, true), 403);

        return $next($request);
    }
}
