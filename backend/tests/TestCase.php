<?php

namespace Tests;

use App\Models\User;
use App\Services\TokenService;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

abstract class TestCase extends BaseTestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        // Named throttles share the in-memory cache for the lifetime of the
        // PHPUnit process. Isolate tests while preserving rate-limit behavior
        // inside each individual test case.
        Cache::flush();
    }

    protected function tokenFor(User $user): string
    {
        return app(TokenService::class)->issue($user, Request::create('/tests', 'GET'))['access_token'];
    }
}
