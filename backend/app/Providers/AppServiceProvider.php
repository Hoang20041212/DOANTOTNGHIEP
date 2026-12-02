<?php

namespace App\Providers;

use App\Contracts\MediaStorage;
use App\Contracts\PushGateway;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\Moment;
use App\Models\Order;
use App\Models\Post;
use App\Observers\OrderObserver;
use App\Policies\ConversationPolicy;
use App\Policies\MessagePolicy;
use App\Policies\MomentPolicy;
use App\Policies\PostPolicy;
use App\Services\CloudinaryMediaStorage;
use App\Services\FcmPushGateway;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->bind(MediaStorage::class, CloudinaryMediaStorage::class);
        $this->app->bind(PushGateway::class, FcmPushGateway::class);
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        Gate::policy(Post::class, PostPolicy::class);
        Gate::policy(Moment::class, MomentPolicy::class);
        Gate::policy(Conversation::class, ConversationPolicy::class);
        Gate::policy(Message::class, MessagePolicy::class);
        Order::observe(OrderObserver::class);

        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)->by($request->ip()));
        RateLimiter::for('api', fn (Request $request) => Limit::perMinute(120)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('social-write', fn (Request $request) => Limit::perMinute(30)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('media-upload', fn (Request $request) => Limit::perMinute(12)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('chat-write', fn (Request $request) => Limit::perMinute(60)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('commerce-write', fn (Request $request) => Limit::perMinute(60)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('order-create', fn (Request $request) => Limit::perMinute(6)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('order-write', fn (Request $request) => Limit::perMinute(15)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('payment-create', fn (Request $request) => Limit::perMinute(6)->by($request->user()?->id ?: $request->ip()));
        RateLimiter::for('payment-ipn', fn (Request $request) => Limit::perMinute(120)->by($request->ip()));
    }
}
