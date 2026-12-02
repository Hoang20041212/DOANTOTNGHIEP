<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\ForgotPasswordRequest;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RefreshTokenRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\ResetPasswordRequest;
use App\Http\Resources\AuthUserResource;
use App\Models\DeviceToken;
use App\Models\User;
use App\Services\TokenService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function register(RegisterRequest $request, TokenService $tokens): JsonResponse
    {
        $result = DB::transaction(function () use ($request, $tokens): array {
            $user = User::create($request->safe()->only(['username', 'email', 'password', 'display_name']));

            return ['user' => (new AuthUserResource($user))->resolve($request), ...$tokens->issue($user, $request)];
        });

        return ApiResponse::success($result, 'Đăng ký thành công', 201);
    }

    public function login(LoginRequest $request, TokenService $tokens): JsonResponse
    {
        $login = $request->validated('login');
        $user = User::query()->where('email', $login)->orWhere('username', $login)->first();
        if ($user && Hash::check($request->validated('password'), $user->password) && $user->isSuspended()) {
            return ApiResponse::error('Tài khoản của bạn đang bị hạn chế.', 'ACCOUNT_SUSPENDED', 403, [
                'reason' => $user->suspension_reason,
                'expires_at' => $user->suspended_until?->toISOString(),
            ]);
        }
        if (! $user || ! Hash::check($request->validated('password'), $user->password) || $user->account_status !== 'active') {
            return ApiResponse::error('Thông tin đăng nhập không chính xác', 'UNAUTHENTICATED', 401);
        }

        return ApiResponse::success(['user' => (new AuthUserResource($user))->resolve($request), ...$tokens->issue($user, $request)], 'Đăng nhập thành công');
    }

    public function reactivate(LoginRequest $request, TokenService $tokens): JsonResponse
    {
        $user = User::where('email', $request->validated('login'))->orWhere('username', $request->validated('login'))->first();
        if (! $user || $user->account_status !== 'deactivated' || ! Hash::check($request->validated('password'), $user->password)) {
            return ApiResponse::error('Invalid credentials or account state', 'UNAUTHENTICATED', 401);
        }
        $user->update(['account_status' => 'active']);
        return ApiResponse::success(['user' => (new AuthUserResource($user))->resolve($request), ...$tokens->issue($user, $request)]);
    }

    public function refresh(RefreshTokenRequest $request, TokenService $tokens): JsonResponse
    {
        $result = $tokens->rotate($request->validated('refresh_token'), $request);

        return $result ? ApiResponse::success($result, 'Làm mới token thành công') : ApiResponse::error('Refresh token không hợp lệ hoặc đã hết hạn', 'UNAUTHENTICATED', 401);
    }

    public function logout(Request $request, TokenService $tokens): Response
    {
        if ($deviceToken = $request->input('device_token')) {
            DeviceToken::where('user_id', $request->user()->id)->where('token_hash', hash('sha256', (string) $deviceToken))->delete();
        }
        $tokens->revoke($request->attributes->get('access_session'));

        return response()->noContent();
    }

    public function me(Request $request): JsonResponse
    {
        return ApiResponse::success((new AuthUserResource($request->user()))->resolve($request));
    }

    public function forgotPassword(ForgotPasswordRequest $request, \App\Services\AccountChallengeService $challenges): JsonResponse
    {
        if (! app()->runningUnitTests() && in_array(config('mail.default'), ['log', 'array'], true)) {
            return ApiResponse::error('Email delivery is not configured', 'PENDING_EXTERNAL_CREDENTIALS', 503);
        }
        $user = User::where('email', $request->validated('email'))->where('account_status', 'active')->first();
        $plain = $user ? $challenges->send($user, 'password_reset') : null;
        return ApiResponse::success($plain ? ['reset_token' => $plain] : null, 'If the account exists, a reset code has been sent.');
    }

    public function resetPassword(ResetPasswordRequest $request, \App\Services\AccountChallengeService $challenges): JsonResponse|Response
    {
        $ok = DB::transaction(function () use ($request, $challenges) {
            $user = User::where('email', $request->validated('email'))->where('account_status', 'active')->lockForUpdate()->first();
            if (! $user || ! $challenges->consume($user, 'password_reset', $request->validated('token'))) return false;
            $user->update(['password' => $request->validated('password')]);
            $user->refreshTokens()->whereNull('revoked_at')->update(['revoked_at' => now()]);
            return true;
        });
        return $ok ? response()->noContent() : ApiResponse::error('Invalid or expired reset code', 'VALIDATION_ERROR', 422);
    }
}
