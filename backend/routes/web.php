<?php

use App\Http\Controllers\Admin\AuditLogController;
use App\Http\Controllers\Admin\AuthController as AdminAuthController;
use App\Http\Controllers\Admin\CommerceController;
use App\Http\Controllers\Admin\DashboardController;
use App\Http\Controllers\Admin\ModerationController;
use App\Http\Controllers\Admin\UserController as AdminUserController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::prefix('admin')->name('admin.')->group(function (): void {
    Route::middleware('guest')->group(function (): void {
        Route::get('login', [AdminAuthController::class, 'create'])->name('login');
        Route::post('login', [AdminAuthController::class, 'store'])->name('login.store');
    });
    Route::middleware(['auth', 'admin.role:admin,moderator'])->group(function (): void {
        Route::post('logout', [AdminAuthController::class, 'destroy'])->name('logout');
        Route::get('/', DashboardController::class)->name('dashboard');
        Route::get('moderation', [ModerationController::class, 'queue'])->name('moderation');
        Route::get('reports', [ModerationController::class, 'reports'])->name('reports');
        Route::get('reports/{report}', [ModerationController::class, 'show'])->name('reports.show');
        Route::post('reports/{report}/start', [ModerationController::class, 'start'])->name('reports.start');
        Route::post('reports/{report}/resolve', [ModerationController::class, 'resolve'])->name('reports.resolve');
        Route::get('{type}', [ModerationController::class, 'content'])->whereIn('type', ['posts', 'comments', 'moments', 'products'])->name('content');
        Route::post('content/{type}/{id}/remove', [ModerationController::class, 'remove'])->whereIn('type', ['post', 'comment', 'moment', 'product'])->name('content.remove');
        Route::post('content/{type}/{id}/restore', [ModerationController::class, 'restore'])->whereIn('type', ['post', 'comment', 'moment', 'product'])->name('content.restore');
        Route::post('users/{user}/warn', [AdminUserController::class, 'warn'])->name('users.warn');
        Route::post('users/{user}/suspend', [AdminUserController::class, 'suspend'])->name('users.suspend');
        Route::post('users/{user}/unsuspend', [AdminUserController::class, 'unsuspend'])->name('users.unsuspend');
        Route::post('users/{user}/restrict', [AdminUserController::class, 'restrict'])->name('users.restrict');

        Route::middleware('admin.role:admin')->group(function (): void {
            Route::get('users', [AdminUserController::class, 'index'])->name('users');
            Route::get('users/{user}', [AdminUserController::class, 'show'])->name('users.show');
            Route::post('users/{user}/role', [AdminUserController::class, 'role'])->name('users.role');
            Route::post('users/{user}/verification', [AdminUserController::class, 'verification'])->name('users.verification');
            Route::get('shops', [CommerceController::class, 'shops'])->name('shops');
            Route::post('shops/{shop}/status', [CommerceController::class, 'shopStatus'])->name('shops.status');
            Route::get('orders', [CommerceController::class, 'orders'])->name('orders');
            Route::get('orders/{order}', [CommerceController::class, 'order'])->name('orders.show');
            Route::get('payments', [CommerceController::class, 'payments'])->name('payments');
            Route::get('audit-logs', AuditLogController::class)->name('audit');
        });
    });
});
