<?php

use App\Exceptions\MediaStorageException;
use App\Exceptions\PaymentGatewayException;
use App\Http\Middleware\AuthenticateAccessToken;
use App\Http\Middleware\EnsureAdminRole;
use App\Http\Middleware\EnsureUserCanAct;
use App\Support\ApiResponse;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;
use Symfony\Component\HttpKernel\Exception\TooManyRequestsHttpException;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withBroadcasting(
        __DIR__.'/../routes/channels.php',
        ['prefix' => 'api/v1', 'middleware' => ['api', 'auth.access']],
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->alias([
            'auth.access' => AuthenticateAccessToken::class,
            'admin.role' => EnsureAdminRole::class,
            'user.can' => EnsureUserCanAct::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request): bool => $request->is('api/*') || $request->expectsJson()
        );

        $exceptions->render(function (ValidationException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'success' => false,
                'message' => 'Dữ liệu không hợp lệ',
                'code' => 'VALIDATION_ERROR',
                'errors' => $exception->errors(),
            ], 422);
        });

        $exceptions->render(function (AuthorizationException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'success' => false,
                'message' => 'Bạn không có quyền thực hiện thao tác này',
                'code' => 'FORBIDDEN',
                'errors' => (object) [],
            ], 403);
        });

        $exceptions->render(function (ModelNotFoundException|NotFoundHttpException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'success' => false,
                'message' => 'Không tìm thấy tài nguyên',
                'code' => 'NOT_FOUND',
                'errors' => (object) [],
            ], 404);
        });

        $exceptions->render(function (TooManyRequestsHttpException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'success' => false,
                'message' => 'Bạn thao tác quá nhanh, vui lòng thử lại sau',
                'code' => 'RATE_LIMITED',
                'errors' => (object) [],
            ], 429);
        });

        $exceptions->render(function (UniqueConstraintViolationException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'success' => false,
                'message' => 'Dữ liệu đã tồn tại',
                'code' => 'CONFLICT',
                'errors' => (object) [],
            ], 409);
        });

        $exceptions->render(function (MediaStorageException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return ApiResponse::error(
                $exception->getMessage(),
                $exception->apiCode,
                $exception->httpStatus,
            );
        });

        $exceptions->render(function (PaymentGatewayException $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return ApiResponse::error($exception->getMessage(), $exception->apiCode, $exception->httpStatus);
        });

        $exceptions->render(function (HttpExceptionInterface $exception, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            $status = $exception->getStatusCode();
            [$code, $message] = match ($status) {
                401 => ['UNAUTHENTICATED', 'Vui lòng đăng nhập'],
                403 => ['FORBIDDEN', 'Bạn không có quyền thực hiện thao tác này'],
                404 => ['NOT_FOUND', 'Không tìm thấy tài nguyên'],
                409 => ['CONFLICT', 'Dữ liệu xung đột'],
                413 => ['PAYLOAD_TOO_LARGE', 'Tệp tải lên vượt giới hạn của máy chủ'],
                422 => ['VALIDATION_ERROR', 'Dữ liệu không hợp lệ'],
                429 => ['RATE_LIMITED', 'Bạn thao tác quá nhanh, vui lòng thử lại sau'],
                default => ['SERVER_ERROR', 'Đã có lỗi xảy ra'],
            };

            return response()->json([
                'success' => false,
                'message' => $message,
                'code' => $code,
                'errors' => (object) [],
            ], $status);
        });

        $exceptions->render(function (Throwable $exception, Request $request) {
            if (! $request->is('api/*') || $exception instanceof HttpExceptionInterface) {
                return null;
            }

            report($exception);

            return response()->json([
                'success' => false,
                'message' => 'Đã có lỗi xảy ra. Vui lòng thử lại.',
                'code' => 'SERVER_ERROR',
                'errors' => (object) [],
            ], 500);
        });
    })->create();
